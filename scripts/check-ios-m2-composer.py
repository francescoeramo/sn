"""Synthetic M2 photo composer proof: guarded OCR/HID only, no personal gallery or cloud writes."""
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
from ios_device_settings import set_dynamic_type
from pymobiledevice3.remote.userspace_tunnel import UserspaceRsdTunnel
from pymobiledevice3.remote.core_device.app_service import AppServiceService
from pymobiledevice3.remote.core_device.configuration_service import ConfigurationService
from pymobiledevice3.remote.core_device.screen_capture_service import ScreenCaptureService
from pymobiledevice3.remote.core_device.hid_service import touch_session, TOUCHSCREEN_STATE_CONTACT, TOUCHSCREEN_STATE_RELEASE


async def run(args):
    args.output.mkdir(parents=True, exist_ok=True)
    report = {'scope': 'Synthetic M2 photo composer only; guarded OCR/HID; no gallery or cloud writes',
              'checks': [], 'settings_restored': False, 'normal_launch_restored': False, 'status': 'failed'}
    def check(name, condition):
        report['checks'].append({'name': name, 'passed': bool(condition)})
        print(name + ': ' + ('passed' if condition else 'failed'), flush=True)
        if not condition: raise AssertionError(name)

    async with await create_using_usbmux() as lockdown:
        async with InstallationProxyService(lockdown) as installed:
            apps = await installed.get_apps()
        bundles = [b for b in apps if b == 'it.sn.app' or b.endswith('.it.sn.app')]
        if len(bundles) != 1: raise ValueError('Serve una sola build SN sul dispositivo USB.')
        bundle = bundles[0]
        async with UserspaceRsdTunnel() as rsd:
            async with ConfigurationService(rsd) as config:
                original_style = await config.get_user_interface_style()
                try:
                    for appearance in args.appearance:
                        async with await HouseArrestService.create(lockdown, bundle) as files, touch_session(rsd) as hid:
                            run_id = str(uuid.uuid4())
                            await config.set_user_interface_style(appearance)
                            environment = {'SN_M1_UI_FIXTURE': '1', 'SN_M1_FIXTURE_SCREEN': 'story-compose', 'SN_M2_UI_RUN_ID': run_id}
                            async with AppServiceService(rsd) as apps:
                                try:
                                    await apps.launch_application(bundle, environment=environment)
                                except Exception as error:
                                    # CoreDevice may race process termination between fixture runs.
                                    # Retry only this local launch once, never an app/network write.
                                    if 'process identifier' not in str(error):
                                        raise
                                    await asyncio.sleep(1)
                                    await apps.launch_application(bundle, environment=environment)
                            async def snapshot(name):
                                for _ in range(8):
                                    async with ScreenCaptureService(rsd) as screen:
                                        data = (await screen.capture_screenshot())['image']
                                    ocr = subprocess.run(['tesseract', 'stdin', 'stdout', 'tsv'], input=data,
                                                         capture_output=True, check=True, timeout=10)
                                    words = list(csv.DictReader(io.StringIO(ocr.stdout.decode()), delimiter='\t'))
                                    text = ' '.join(w['text'].casefold() for w in words if w['text'].strip())
                                    expected = r'collaudo m[1il]' if name in ('feed', 'before-nuova') else r'collaudo m[2z]'
                                    marker = re.search(expected, text) and 'dati locali' in text
                                    if marker: break
                                    await asyncio.sleep(.5)
                                if not marker:
                                    report['frame_signals'] = {token: token in text for token in ('collaudo', 'm1', 'm2', 'dati', 'locali', 'seconda', 'storie')}
                                check(appearance + '_' + name + '_fixture', marker)
                                if name in ('discard', 'before-scarta', 'before-annulla', 'before-pubblica'):
                                    width, height = struct.unpack('>II', data[16:24])
                                    bottom = name in ('discard', 'before-scarta')
                                    crop_height = round(height * (.25 if bottom else .08))
                                    offset = height - crop_height if bottom else round(height * .08)
                                    channel = ('R' if appearance == 'dark' else 'G') if bottom else ('B' if appearance == 'dark' else 'R')
                                    masked = subprocess.run(['magick', 'png:-', '-crop',
                                        f'{width}x{crop_height}+0+{offset}', '-channel', channel, '-separate',
                                        '-threshold', '50%', 'png:-'], input=data, capture_output=True,
                                        check=True, timeout=10).stdout
                                    extra = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '6', 'tsv'],
                                        input=masked, capture_output=True, check=True, timeout=10)
                                    for word in csv.DictReader(io.StringIO(extra.stdout.decode()), delimiter='\t'):
                                        word['top'] = str(int(word['top']) + offset)
                                        words.append(word)
                                    text = ' '.join(w['text'].strip().casefold() for w in words if w['text'].strip())
                                (args.output / (appearance + '-' + name + '.png')).write_bytes(data)
                                return text, words, struct.unpack('>II', data[16:24])
                            async def tap_word(word):
                                _, words, (width, height) = await snapshot('before-' + word)
                                matches = []
                                for candidate in words:
                                    if candidate['text'].strip().casefold() != word:
                                        continue
                                    if not any(abs(int(candidate['left']) - int(existing['left'])) < 30 and
                                               abs(int(candidate['top']) - int(existing['top'])) < 30 for existing in matches):
                                        matches.append(candidate)
                                check(appearance + '_unique_' + word, len(matches) == 1)
                                target = matches[0]
                                x = round((int(target['left']) + int(target['width']) / 2) * 65535 / width)
                                y = round((int(target['top']) + int(target['height']) / 2) * 65535 / height)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, y)
                                await asyncio.sleep(.05)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, x, y)
                                await asyncio.sleep(.5)
                            await asyncio.sleep(1)
                            await snapshot('feed')
                            await tap_word('nuova')
                            text, _, _ = await snapshot('composer')
                            check(appearance + '_story_composer', 'nuova storia' in text and '128' in text)
                            check(appearance + '_seeded_description', 'foto di collaudo' in text)
                            check(appearance + '_warning', 'avviso di collaudo' in text)
                            async with AccessibilityAudit(rsd) as ax:
                                original_size = next(s.value for s in await ax.settings() if s.key == 'DYNAMIC_TYPE')
                                try:
                                    actual = await set_dynamic_type(ax, 1.0)
                                    check(appearance + '_maximum_text_applied', actual == 1.0)
                                    await snapshot('maximum-text')
                                finally:
                                    restored = await set_dynamic_type(ax, original_size)
                                    check(appearance + '_text_restored', abs(restored - original_size) < .001)
                            await tap_word('annulla')
                            text, _, _ = await snapshot('discard')
                            check(appearance + '_discard_confirmation', 'scartare' in text and 'scarta storia' in text)
                            await tap_word('scarta')
                            await snapshot('feed')
                            data = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(appearance + '_discard_never_publishes', '/api/native/story' not in data['requests'])
                            await tap_word('nuova')
                            await snapshot('composer')
                            await tap_word('pubblica')
                            await asyncio.sleep(1)
                            await snapshot('feed')
                            data = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(appearance + '_current_run', data.get('run_id') == run_id)
                            check(appearance + '_one_upload', data['requests'].count('/api/native/upload') == 1)
                            check(appearance + '_one_publication', data['requests'].count('/api/native/story') == 1)
                            check(appearance + '_refresh_after_publication', data['requests'][-1] == '/api/native/stories')
                    report['status'] = 'passed'
                finally:
                    try:
                        await config.set_user_interface_style(original_style)
                        report['settings_restored'] = True
                    finally:
                        try:
                            async with AppServiceService(rsd) as apps:
                                await apps.launch_application(bundle)
                            report['normal_launch_restored'] = True
                        finally:
                            if not report['settings_restored'] or not report['normal_launch_restored']:
                                report['status'] = 'failed'
                            (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--appearance', nargs='+', choices=['dark', 'light'], default=['dark', 'light'])
    parser.add_argument('--output', type=Path, default=Path('.impeccable/review/m2-composer'))
    asyncio.run(run(parser.parse_args()))
