"""Synthetic M2 video and private receipts proof: guarded OCR/HID only, no personal gallery or cloud writes."""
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
    report = {'scope': 'Synthetic M2 video and private receipts only; guarded OCR/HID; no gallery or cloud writes',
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
                            environment = {'SN_M1_UI_FIXTURE': '1', 'SN_M1_FIXTURE_SCREEN': 'video-offscreen' if args.offscreen else 'video', 'SN_M2_UI_RUN_ID': run_id}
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
                                    expected = r'collaudo m[1il]' if name in ('feed', 'before-prova') else r'collaudo m[2z]'
                                    marker = re.search(expected, text) and 'dati locali' in text
                                    if marker: break
                                    await asyncio.sleep(.5)
                                if not marker:
                                    report['frame_signals'] = {token: token in text for token in ('collaudo', 'm1', 'm2', 'dati', 'locali', 'seconda', 'storie')}
                                check(appearance + '_' + name + '_fixture', marker)
                                if name.startswith('before-') or name in ('paused', 'hidden', 'after-end', 'viewers'):
                                    width, height = struct.unpack('>II', data[16:24])
                                    masked = subprocess.run(['magick', 'png:-', '-channel', 'B' if appearance == 'dark' else 'R',
                                        '-separate', '-threshold', '50%', 'png:-'], input=data,
                                        capture_output=True, check=True, timeout=10).stdout
                                    extra = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '11', 'tsv'],
                                        input=masked, capture_output=True, check=True, timeout=10)
                                    words += list(csv.DictReader(io.StringIO(extra.stdout.decode()), delimiter='\t'))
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
                            async def network():
                                data = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(appearance + '_network_current_run', data.get('run_id') == run_id)
                                return data['requests']
                            async def private_file(expected):
                                data = json.loads(await files.get_file_contents('/Documents/m2-video-state.json'))
                                check(appearance + '_file_current_run', data.get('run_id') == run_id)
                                check(appearance + ('_private_file_exists' if expected else '_private_file_removed'), data.get('has_private_file') is expected)
                            await asyncio.sleep(1)
                            await snapshot('feed')
                            await tap_word('prova')
                            if args.offscreen:
                                await asyncio.sleep(1)
                                await snapshot('offscreen')
                                paths = await network()
                                check(appearance + '_offscreen_media_loaded', any(p.startswith('/api/media') for p in paths))
                                check(appearance + '_offscreen_receipt_not_sent', '/api/native/story/view' not in paths)
                                await private_file(True)
                                await tap_word('chiudi')
                                await snapshot('feed')
                                await private_file(False)
                                continue
                            text, _, _ = await snapshot('protected')
                            check(appearance + '_warning_before_video', 'avviso storia sintetica' in text and 'video pronto' not in text)
                            paths = await network()
                            check(appearance + '_no_media_or_receipt_before_consent', not any(p.startswith('/api/media') or p == '/api/native/story/view' for p in paths))
                            await tap_word('mostra')
                            await asyncio.sleep(.5)
                            await tap_word('pausa')
                            text, _, _ = await snapshot('paused')
                            check(appearance + '_pause_control_shows_resume', 'riprendi' in text)
                            await private_file(True)
                            paths = await network()
                            check(appearance + '_single_visible_receipt', paths.count('/api/native/story/view') == 1)
                            await tap_word('nascondi')
                            await private_file(False)
                            text, _, _ = await snapshot('hidden')
                            check(appearance + '_hidden_again', 'mostra storia' in text and 'video pronto' not in text)
                            await tap_word('mostra')
                            await tap_word('riprendi')
                            await asyncio.sleep(9)
                            text, _, _ = await snapshot('after-end')
                            check(appearance + '_advanced_at_video_end', 'avviso seconda storia' in text)
                            paths = await network()
                            check(appearance + '_no_duplicate_receipt', paths.count('/api/native/story/view') == 1)
                            check(appearance + '_no_next_warning_prefetch', not any('story-2' in p and p.startswith('/api/media') for p in paths))
                            await private_file(False)
                            await tap_word('visto')
                            text, _, _ = await snapshot('viewers')
                            check(appearance + '_private_viewer_visible', 'lettore sintetico' in text and 'solo a te' in text)
                            paths = await network()
                            check(appearance + '_only_own_viewers_requested', sum(p.startswith('/api/native/story/viewers?') for p in paths) == 1)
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
    parser.add_argument('--offscreen', action='store_true', help='Prove loaded offscreen media never sends a view receipt')
    parser.add_argument('--appearance', nargs='+', choices=['dark', 'light'], default=['dark', 'light'])
    parser.add_argument('--output', type=Path, default=Path('.impeccable/review/m2-video'))
    asyncio.run(run(parser.parse_args()))
