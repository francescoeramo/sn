"""Synthetic advanced post composer proof: guarded OCR/HID only, no personal gallery or cloud writes."""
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
    report = {'scope': 'Synthetic advanced publication only; guarded OCR/HID; no gallery or cloud writes',
              'mode': args.mode, 'checks': [], 'settings_restored': False, 'normal_launch_restored': False, 'status': 'failed'}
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
        async def launch(rsd, environment=None):
            for attempt in range(2):
                try:
                    async with AppServiceService(rsd) as service:
                        return await service.launch_application(bundle, environment=environment)
                except Exception as error:
                    if attempt or not any(code in str(error) for code in ('10002', '10004', 'process identifier')):
                        raise
                    await asyncio.sleep(1)

        async with UserspaceRsdTunnel() as rsd:
            async with ConfigurationService(rsd) as config:
                original_style = await config.get_user_interface_style()
                try:
                    for appearance in args.appearance:
                        async with touch_session(rsd) as hid:
                            run_id = str(uuid.uuid4())
                            await config.set_user_interface_style(appearance)
                            environment = {'SN_M1_UI_FIXTURE': '1', 'SN_M1_FIXTURE_SCREEN': 'advanced-' + args.mode, 'SN_M2_UI_RUN_ID': run_id}
                            await launch(rsd, environment)
                            async def snapshot(name):
                                for _ in range(8):
                                    async with ScreenCaptureService(rsd) as screen:
                                        data = (await screen.capture_screenshot())['image']
                                    segmentation = '11' if name == 'before-prima' or name.startswith('maximum-text') else '3'
                                    ocr = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', segmentation, 'tsv'],
                                                         input=data, capture_output=True, check=True, timeout=10)
                                    words = list(csv.DictReader(io.StringIO(ocr.stdout.decode()), delimiter='\t'))
                                    crop = subprocess.run(['magick', '-', '-crop', '100%x28%+0+0', '+repage', 'png:-'], input=data, capture_output=True, check=True, timeout=10)
                                    header = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '11', 'tsv'], input=crop.stdout, capture_output=True, check=True, timeout=10)
                                    words.extend(csv.DictReader(io.StringIO(header.stdout.decode()), delimiter='\t'))

                                    text = ' '.join(w['text'].casefold() for w in words if w['text'].strip())
                                    expected = r'collaudo\s+m\s*[1il]' if name in ('feed', 'before-nuovo') else r'collaudo\s+m\s*[2z]'
                                    marker = re.search(expected, text) and re.search(r'dati\s+local[il1!|]', text)
                                    if not marker:
                                        width, height = struct.unpack('>II', data[16:24])
                                        strip = subprocess.run(['magick', '-', '-crop', f'{width}x{round(height * .08)}+0+{round(height * .12)}', '+repage', '-normalize', 'png:-'], input=data, capture_output=True, check=True, timeout=10)
                                        marker_ocr = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '6'], input=strip.stdout, capture_output=True, check=True, timeout=10).stdout.decode().casefold()
                                        marker = re.search(expected, marker_ocr) and re.search(r'dati\s+local[il1!|]', marker_ocr)
                                    if marker: break
                                    await asyncio.sleep(.5)
                                if not marker:
                                    report['frame_signals'] = {token: token in text for token in ('collaudo', 'm1', 'm2', 'dati', 'locali', 'seconda', 'storie')}
                                check(appearance + '_' + name + '_fixture', marker)
                                if name in ('discard', 'before-scarta', 'before-annulla', 'before-pubblica', 'before-chiudi'):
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
                                if word == 'prima':
                                    await asyncio.sleep(1)
                                text, words, (width, height) = await snapshot('before-' + word)
                                if word == 'nuovo':
                                    # Observed native compose icon in the guarded 1206x2622 feed.
                                    check(appearance + '_compose_portrait', width == 1206 and height == 2622)
                                    if 'storie' not in text:
                                        check(appearance + '_known_fixture_profile', 'persona sintetica' in text and 'profilo' in text)
                                        # Observed native back arrow on the synthetic profile.
                                        await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, 2608, 8070)
                                        await asyncio.sleep(.05)
                                        await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, 2608, 8070)
                                        await asyncio.sleep(.8)
                                        text, _, _ = await snapshot('before-nuovo')
                                    check(appearance + '_compose_feed_root', 'storie' in text)
                                    await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, 60862, 7998)
                                    await asyncio.sleep(.05)
                                    await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, 60862, 7998)
                                    await asyncio.sleep(.5)
                                    return
                                matches = []
                                for candidate in words:
                                    if candidate['text'].strip().casefold() != word:
                                        continue
                                    if word == 'chiudi' and int(candidate['top']) >= height * .15:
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
                            await tap_word('nuovo')
                            text, _, _ = await snapshot('composer')
                            check(appearance + '_post_composer', 'nuovo post' in text and ('2200' in text or '2.200' in text))
                            check(appearance + '_seeded_body', 'pubblicazione di collaudo' in text)
                            async def scroll_down(gentle=False):
                                await snapshot('before-scroll')
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, 50000, 53000)
                                for y in (range(52000, 36000, -1000) if gentle else range(50000, 18000, -4000)):
                                    await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, 50000, y)
                                    await asyncio.sleep(.06 if gentle else .04)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, 50000, 36000 if gentle else 18000)
                                await asyncio.sleep(2)
                            if args.mode != 'lost':
                                for index in range(3):
                                    await scroll_down()
                                    await snapshot('details-' + str(index))
                                    if args.mode == 'carousel' and index == 0:
                                        await tap_word('prima')
                                        await snapshot('reordered')
                                async with AccessibilityAudit(rsd) as ax:
                                    original_size = next(s.value for s in await ax.settings() if s.key == 'DYNAMIC_TYPE')
                                    try:
                                        actual = await set_dynamic_type(ax, 1.0)
                                        check(appearance + '_maximum_text_applied', actual == 1.0)
                                        max_text, _, _ = await snapshot('maximum-text')
                                        if args.mode in ('carousel', 'poll'):
                                            for detail in range(12 if args.mode == 'poll' else 10):
                                                await scroll_down(gentle=True)
                                                detail_text, _, _ = await snapshot('maximum-text-details-' + str(detail))
                                                detail_text = re.sub(r'[^\w\s]', ' ', detail_text)
                                                detail_text = re.sub(r'\bv{1,2}\b', ' ', detail_text)
                                                max_text = ' '.join((max_text + ' ' + detail_text).split())
                                                if args.mode == 'poll' and all(value in max_text for value in ('prima scelta', 'seconda scelta', 'terza scelta', 'aggiungi risposta', 'rimuovi ultima risposta', 'senza scadenza')):
                                                    break
                                                if args.mode == 'carousel' and 'sposta prima' in max_text and 'sposta dopo' in max_text:
                                                    break
                                            if args.mode == 'poll':
                                                for value in ('prima scelta', 'seconda scelta', 'terza scelta', 'aggiungi risposta', 'rimuovi ultima risposta', 'senza scadenza'):
                                                    check(appearance + '_maximum_text_readable_' + value.replace(' ', '_'), value in max_text)
                                    finally:
                                        restored = await set_dynamic_type(ax, original_size)
                                        check(appearance + '_text_restored', abs(restored - original_size) < .001)
                                await tap_word('annulla')
                                text, _, _ = await snapshot('discard')
                                check(appearance + '_discard_confirmation', 'scarta post' in text)
                                await tap_word('scarta')
                                await snapshot('feed')
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    data = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(appearance + '_discard_never_publishes', '/api/native/post' not in data['requests'])
                                await tap_word('nuovo')
                                await snapshot('composer')
                                if args.mode == 'carousel':
                                    await scroll_down()
                                    await tap_word('prima')
                                    await snapshot('reordered-for-publication')
                            await tap_word('pubblica')
                            await asyncio.sleep(1)
                            if args.mode == 'lost':
                                text, _, _ = await snapshot('uncertain')
                                check(appearance + '_uncertain_visible', 'non confermato' in text and 'duplicati' in text)
                                check(appearance + '_uncertain_no_retry_advice', 'try again' not in text and 'please retry' not in text)
                                async with AccessibilityAudit(rsd) as ax:
                                    original_size = next(s.value for s in await ax.settings() if s.key == 'DYNAMIC_TYPE')
                                    try:
                                        actual = await set_dynamic_type(ax, 1.0)
                                        check(appearance + '_uncertain_maximum_text_applied', actual == 1.0)
                                        await snapshot('uncertain-maximum-text')
                                    finally:
                                        restored = await set_dynamic_type(ax, original_size)
                                        check(appearance + '_uncertain_text_restored', abs(restored - original_size) < .001)
                                await tap_word('chiudi')
                            await snapshot('feed')
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                data = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(appearance + '_current_run', data.get('run_id') == run_id)
                            check(appearance + '_expected_uploads', data['requests'].count('/api/native/upload') == (0 if args.mode == 'poll' else 2))
                            check(appearance + '_one_publication', data['requests'].count('/api/native/post') == 1)
                            publication = data['publications'][0]
                            if args.mode == 'poll':
                                check(appearance + '_poll_payload', publication['poll'] == {'options': ['Prima scelta', 'Seconda scelta', 'Terza scelta'], 'duration': None})
                                check(appearance + '_poll_without_media', publication.get('media') is None and publication['media_path'] is None)
                            else:
                                media = publication['media']
                                check(appearance + '_ordered_metadata', [item['caption'] for item in media] == (['Seconda didascalia', 'Prima didascalia'] if args.mode == 'carousel' else ['Prima didascalia', 'Seconda didascalia']))
                                check(appearance + '_unique_upload_paths', len(set(item['media_path'] for item in media)) == 2)
                                if args.mode == 'collaboration':
                                    check(appearance + '_collaboration_payload', publication['collaborators'] == ['00000000-0000-4000-8000-000000000002'])
                                else:
                                    check(appearance + '_ordinary_carousel', 'collaborators' not in publication)

                            if args.mode != 'lost':
                                publication_index = data['requests'].index('/api/native/post')
                                check(appearance + '_refresh_after_publication', '/api/native/bootstrap' in data['requests'][publication_index + 1:])
                    report['status'] = 'passed'
                finally:
                    try:
                        await config.set_user_interface_style(original_style)
                        report['settings_restored'] = True
                    finally:
                        try:
                            await launch(rsd)
                            report['normal_launch_restored'] = True
                        finally:
                            if not report['settings_restored'] or not report['normal_launch_restored']:
                                report['status'] = 'failed'
                            (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--mode', choices=['carousel', 'poll', 'collaboration', 'lost'], required=True)
    parser.add_argument('--appearance', nargs='+', choices=['dark', 'light'], default=['dark', 'light'])
    parser.add_argument('--output', type=Path, default=Path('.impeccable/review/advanced-composer'))
    options = parser.parse_args()
    for attempt in range(2):
        try:
            asyncio.run(run(options))
            break
        except AssertionError:
            # A first launch after reinstall can return the old normal process.
            # Retry only when no fixture was recognized and no input was sent;
            # never repeat a publication or a partially exercised scenario.
            report = json.loads((options.output / 'report.json').read_text())
            checks = report.get('checks', [])
            safe_launch_retry = (attempt == 0 and len(checks) == 1
                                 and checks[0]['name'].endswith('_feed_fixture')
                                 and not checks[0]['passed']
                                 and report.get('settings_restored')
                                 and report.get('normal_launch_restored'))
            if not safe_launch_retry:
                raise
            print('Retrying local fixture launch before any input', flush=True)
