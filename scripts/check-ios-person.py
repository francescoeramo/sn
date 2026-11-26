#!/usr/bin/env python3
"""Visited-profile UI checks using guarded synthetic screenshots and HID only."""
import argparse
import asyncio
import csv
import io
import json
import re
import struct
import subprocess
import uuid
from pathlib import Path

from pymobiledevice3.lockdown import create_using_usbmux
from pymobiledevice3.services.installation_proxy import InstallationProxyService
from pymobiledevice3.services.house_arrest import HouseArrestService
from pymobiledevice3.services.accessibilityaudit import AccessibilityAudit
from pymobiledevice3.remote.userspace_tunnel import UserspaceRsdTunnel
from pymobiledevice3.remote.core_device.app_service import AppServiceService
from pymobiledevice3.remote.core_device.configuration_service import ConfigurationService
from pymobiledevice3.remote.core_device.screen_capture_service import ScreenCaptureService
from pymobiledevice3.remote.core_device.hid_service import touch_session, TOUCHSCREEN_STATE_CONTACT, TOUCHSCREEN_STATE_RELEASE
from ios_device_settings import set_dynamic_type


async def run(args):
    args.output.mkdir(parents=True, exist_ok=True)
    report = {'status': 'failed', 'scope': 'Synthetic visited-profile UI only; no gallery, AX tree or cloud writes',
              'checks': [], 'settings_restored': False, 'normal_launch_restored': False}

    def check(name, passed):
        report['checks'].append({'name': name, 'passed': bool(passed)})
        print(name + ': ' + ('passed' if passed else 'failed'), flush=True)
        if not passed:
            raise AssertionError(name)

    async with await create_using_usbmux() as lockdown:
        async with InstallationProxyService(lockdown) as service:
            apps = await service.get_apps()
        bundles = [b for b in apps if b == 'it.sn.app' or b.endswith('.it.sn.app')]
        if len(bundles) != 1:
            raise ValueError('Serve una sola build SN USB.')
        bundle = bundles[0]
        async with UserspaceRsdTunnel() as rsd:
            async with ConfigurationService(rsd) as config, touch_session(rsd) as hid:
                original_style = await config.get_user_interface_style()
                try:
                    for appearance, mode in [('dark', 'person'), ('light', 'person'),
                                             ('light', 'person-empty'), ('light', 'person-denied')]:
                        prefix = appearance + '-' + mode
                        await config.set_user_interface_style(appearance)
                        run_id = str(uuid.uuid4())
                        async with AppServiceService(rsd) as service:
                            await service.launch_application(bundle, environment={
                                'SN_M1_UI_FIXTURE': '1', 'SN_M1_FIXTURE_SCREEN': mode, 'SN_M2_UI_RUN_ID': run_id})

                        async def snapshot(name):
                            for _ in range(10):
                                await asyncio.sleep(.3)
                                async with ScreenCaptureService(rsd) as screen:
                                    data = (await screen.capture_screenshot())['image']
                                width, height = struct.unpack('>II', data[16:24])
                                result = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '11', 'tsv'], input=data,
                                                        capture_output=True, check=True, timeout=15)
                                words = list(csv.DictReader(io.StringIO(result.stdout.decode()), delimiter='\t'))
                                text = ' '.join(w['text'].strip().lower() for w in words if w['text'].strip())
                                banner = subprocess.run(['magick', 'png:-', '-crop', f'{width}x{round(height * .14)}+0+0', 'png:-'],
                                                        input=data, capture_output=True, check=True, timeout=10).stdout
                                extra = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '11'], input=banner,
                                                       capture_output=True, check=True, timeout=10).stdout.decode().lower()
                                signal = ' '.join((text + ' ' + extra).split())
                                marker = re.search(r'dati local[il1]', signal) and 'collaudo' in signal
                                if width < height and marker:
                                    (args.output / (prefix + '-' + name + '.png')).write_bytes(data)
                                    return text, words, width, height
                            report['missing_marker_stage'] = prefix + '-' + name
                            report['marker_signals'] = {token: token in signal for token in ['collaudo', 'dati', 'locali', 'persona', '085']}
                            raise ValueError('Fixture portrait marker missing; screenshot discarded, no touches.')

                        async def tap_word(word, below_banner=False):
                            _, words, width, height = await snapshot('before-' + word)
                            matches = [w for w in words if w['text'].strip().lower() == word
                                       and (not below_banner or int(w['top']) > height * .17)]
                            check(prefix + '_target_' + word, bool(matches))
                            target = min(matches, key=lambda w: int(w['top']))
                            x = round((int(target['left']) + int(target['width']) / 2) * 65535 / width)
                            y = round((int(target['top']) + int(target['height']) / 2) * 65535 / height)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, y)
                            await asyncio.sleep(.05)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, x, y)
                            await asyncio.sleep(.5)

                        await snapshot('feed')
                        await tap_word('collaudo', below_banner=True)
                        text, _, _, _ = await snapshot('opened')
                        if mode == 'person-denied':
                            check(prefix + '_error_recovery', 'riprova' in text and 'non riesco' in text)
                            check(prefix + '_no_old_posts', 'post collaudo' not in text)
                            await tap_word('riprova')
                            text, _, _, _ = await snapshot('retry')
                            check(prefix + '_retry_remains_safe', 'non riesco' in text and 'post collaudo' not in text)
                        else:
                            check(prefix + '_metadata', 'persona sintetica' in text and 'biografia sintetica locale' in text)
                            check(prefix + '_private_label', 'profilo privato' in text)
                            if mode == 'person-empty':
                                check(prefix + '_empty_state', 'nessun post visibile' in text and 'carica' not in text)
                            else:
                                check(prefix + '_first_page', '003' in text and '002' in text and '001' not in text)
                                await tap_word('carica')
                                text, _, _, _ = await snapshot('all-posts')
                                check(prefix + '_next_page', '001' in text and 'tutti i post visibili' in text and 'precedenti' not in text)
                                async with AccessibilityAudit(rsd) as ax:
                                    original_size = next(s.value for s in await ax.settings() if s.key == 'DYNAMIC_TYPE')
                                    try:
                                        await set_dynamic_type(ax, 1.0)
                                        check(prefix + '_maximum_text_applied', True)
                                        # Return to the document top after the size change; List preserves its offset.
                                        for _ in range(3):
                                            await snapshot('before-scroll')
                                            x = round(65535 * .85)
                                            await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, round(65535 * .32))
                                            for step in range(1, 13):
                                                await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, round(65535 * (.32 + .5 * step / 12)))
                                                await asyncio.sleep(.025)
                                            await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, x, round(65535 * .82))
                                            await asyncio.sleep(.5)
                                        await snapshot('maximum-text')
                                    finally:
                                        await set_dynamic_type(ax, original_size)
                                        check(prefix + '_text_restored', True)
                        await tap_word('sn')
                        text, _, _, _ = await snapshot('after-back')
                        check(prefix + '_back_to_feed', '085' in text and 'persona sintetica' not in text)
                        async with await HouseArrestService.create(lockdown, bundle) as files:
                            network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                        check(prefix + '_current_run', network.get('run_id') == run_id)
                        paths = network['requests']
                        check(prefix + '_visited_api_used', any(p.startswith('/api/native/person?id=') for p in paths))
                        check(prefix + '_no_content_writes', not any(p.startswith('/api/native/post') or p.startswith('/api/native/upload') for p in paths))
                    report['status'] = 'passed'
                finally:
                    try:
                        await config.set_user_interface_style(original_style)
                        report['settings_restored'] = True
                    finally:
                        try:
                            async with AppServiceService(rsd) as service:
                                await service.launch_application(bundle)
                            report['normal_launch_restored'] = True
                        finally:
                            if not report['settings_restored'] or not report['normal_launch_restored']:
                                report['status'] = 'failed'
                            (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=Path('.impeccable/review/person-profile'))
    asyncio.run(run(parser.parse_args()))
