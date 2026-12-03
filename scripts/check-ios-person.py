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
                    cases = ([('dark', 'relationships-private'), ('light', 'relationships-public'),
                              ('light', 'relationships-lost'), ('light', 'relationships-reject')]
                             if args.relationships else [('dark', 'person'), ('light', 'person'),
                                                        ('light', 'person-empty'), ('light', 'person-denied')])
                    if args.m3:
                        cases = [('light', 'm3-blocks'), ('light', 'm3-alerts'), ('light', 'm3-shares'),
                                 ('light', 'm3-group-link'), ('light', 'm3-chat-link')]
                        report['scope'] = 'Synthetic blocked accounts, notification destinations and sharing'
                    if args.chat_thread:
                        cases = [('light', 'chat-thread'), ('light', 'chat-image'), ('light', 'chat-compose'), ('light', 'chat-manage')]
                        report['scope'] = 'Synthetic direct encrypted conversation UI'
                    if args.chat_device:
                        cases = [('light', 'chat-device')]
                        report['scope'] = 'Synthetic Keychain identity and public chat device registration UI'
                    if args.chat_groups:
                        cases = [('light', 'chat-groups')]
                        report['scope'] = 'Synthetic chat group creation and invitation UI'
                    if args.circles:
                        cases = [('light', 'circles')]
                        report['scope'] = 'Synthetic circle membership and private timeline UI'
                    if args.feed_ui:
                        cases = [('dark', 'feed-avatar'), ('light', 'feed-carousel')]
                        report['scope'] = 'Synthetic icon toolbar, avatar and carousel UI'
                    if args.collaboration:
                        cases = [('dark', 'album-invitations'), ('light', 'album-invitations-reject'),
                                 ('light', 'album-permissions')]
                        report['scope'] = 'Synthetic collaborative invitation and permission UI'
                    if args.album:
                        album_mode = 'album-contribute' if args.contribute_album else 'album-close' if args.close_album else 'album'
                        cases = [('light', album_mode)]
                        report['scope'] = 'Synthetic collaborative album UI'
                    if args.search:
                        cases = [('light', 'search')]
                        report['scope'] = 'Synthetic post search UI'
                    if args.poll:
                        cases = [('light', 'poll-vote')]
                        report['scope'] = 'Synthetic post poll UI'
                    if args.reactions:
                        cases = [('light', 'reactions')]
                        report['scope'] = 'Synthetic private post reaction UI'
                    if args.saved:
                        cases = [('light', 'saved')]
                        report['scope'] = 'Synthetic saved-post UI'
                    if args.comments:
                        cases = [('light', 'comments')]
                        report['scope'] = 'Synthetic post comments UI'
                    if args.case:
                        selected = set(args.case)
                        if selected - {mode for _, mode in cases}:
                            raise ValueError('Selected case does not belong to this suite.')
                        cases = [(appearance, mode) for appearance, mode in cases if mode in selected]
                    report['cases'] = [mode for _, mode in cases]
                    for appearance, mode in cases:
                        prefix = appearance + '-' + mode
                        await config.set_user_interface_style(appearance)
                        run_id = str(uuid.uuid4())
                        fixture_mode = 'm3-alerts' if mode in ('m3-group-link', 'm3-chat-link') else mode
                        environment = {'SN_M1_UI_FIXTURE': '1', 'SN_M1_FIXTURE_SCREEN': fixture_mode, 'SN_M2_UI_RUN_ID': run_id}
                        for attempt in range(2):
                            try:
                                async with AppServiceService(rsd) as service:
                                    await asyncio.wait_for(service.launch_application(bundle, environment=environment), 30)
                                break
                            except Exception as error:
                                # Retry only a local launch race, never an HTTP mutation.
                                if attempt or not any(code in str(error) for code in ('code 10002', 'code 10004')):
                                    raise
                                await asyncio.sleep(1)

                        async def snapshot(name):
                            for _ in range(10):
                                await asyncio.sleep(.3)
                                async with ScreenCaptureService(rsd) as screen:
                                    data = (await screen.capture_screenshot())['image']
                                width, height = struct.unpack('>II', data[16:24])
                                ocr_data = data
                                if appearance == 'dark' and name.startswith('action-sheet-'):
                                    ocr_data = subprocess.run(
                                        ['magick', 'png:-', '-channel', 'R', '-separate', '-threshold', '48%', '-negate', 'PNG24:-'],
                                        input=data, capture_output=True, check=True, timeout=10,
                                    ).stdout
                                elif name in ('before-scrivi', 'after-send', 'before-testo', 'before-aggiungi', 'before-rimuovi', 'before-nome', 'before-messaggio'):
                                    ocr_data = subprocess.run(
                                        ['magick', 'png:-', '-colorspace', 'gray', '-threshold', '94%', '-strip', 'PNG24:-'],
                                        input=data, capture_output=True, check=True, timeout=10,
                                    ).stdout
                                result = subprocess.run(['tesseract', 'stdin', 'stdout', '--psm', '11', 'tsv'], input=ocr_data,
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

                        async def tap_word(word, below_banner=False, last=False, dialog=False, switch=False, hold=.05, rightmost=False, action_sheet=False):
                            stage = 'action-sheet-' if action_sheet else 'confirm-' if dialog else 'before-'
                            _, words, width, height = await snapshot(stage + word)
                            aliases = {'segui': {'segui', 'segqui'},
                                       'immagine': {'immagine', 'apriimmagine'},
                                       'ora': {'ora', '1ora'},
                                       'messaggi': {'messaggi', 'messaqqi'}}.get(word, {word})
                            matches = [w for w in words if (w['text'].strip().lower() in aliases
                                       or (word == 'messaggi' and re.fullmatch(r'messa[gq]{1,3}[ijly]', w['text'].strip().lower())))
                                       and (not below_banner or int(w['top']) > height * .17)
                                       and (not dialog or height * .36 < int(w['top']) < height * .60)
                                       and (not action_sheet or int(w['top']) > height * .70)]
                            check(prefix + '_target_' + word, bool(matches))
                            target = (max if last or rightmost else min)(
                                matches, key=lambda w: int(w['left'] if rightmost else w['top']))
                            center_x = width * .85 if switch else int(target['left']) + int(target['width']) / 2
                            x = round(center_x * 65535 / width)
                            y = round((int(target['top']) + int(target['height']) / 2) * 65535 / height)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, y)
                            await asyncio.sleep(hold)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, x, y)
                            await asyncio.sleep(.5)

                        async def tap_profile_tab():
                            await snapshot('before-profile-tab')
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, 49151, 60800)
                            await asyncio.sleep(.05)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, 49151, 60800)
                            await asyncio.sleep(.5)

                        async def tap_post_action(action):
                            _, words, width, height = await snapshot('before-' + action)
                            anchors = [word for word in words if word['text'].strip() == '085']
                            check(prefix + '_post_anchor_' + action, bool(anchors))
                            x_ratio = {'comments': .108, 'reaction': .241, 'album': .374,
                                       'bookmark': .894, 'reaction-menu': .108, 'share': .374}[action]
                            offset = .274 if action == 'reaction-menu' else .128
                            y_pixel = int(anchors[0]['top']) + width * offset
                            check(prefix + '_visible_' + action, height * .16 < y_pixel < height * .88)
                            x = round(65535 * x_ratio)
                            y = round(65535 * y_pixel / height)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, y)
                            await asyncio.sleep(.05)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, x, y)
                            await asyncio.sleep(.5)

                        async def type_fixture_text(value):
                            from pymobiledevice3.remote.core_device.hid_service import ASCII_TO_HID

                            await snapshot('before-typing')
                            keyboard = await hid.create_keyboard_service()
                            await asyncio.sleep(.35)
                            try:
                                for letter in value:
                                    usage, _ = ASCII_TO_HID[letter]
                                    await hid.send_keyboard(keyboard, [usage])
                                    await asyncio.sleep(.1)
                                    await hid.send_keyboard(keyboard)
                                    await asyncio.sleep(.1)
                            finally:
                                await hid.send_keyboard(keyboard)

                        async def scroll_to(text_to_find, stage, distance=.35):
                            for _ in range(4):
                                text, _, _, _ = await snapshot(stage)
                                if text_to_find in text or (text_to_find == 'messaggi' and re.search(r'\bmessa[gq]{1,3}[ijly]\b', text)):
                                    return text
                                x = round(65535 * .83)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, round(65535 * .76))
                                for step in range(1, 13):
                                    y = round(65535 * (.76 - distance * step / 12))
                                    await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, y)
                                    await asyncio.sleep(.025)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, x, round(65535 * (.76 - distance)))
                                await asyncio.sleep(.4)
                            return text

                        await snapshot('feed')
                        if args.m3 and mode == 'm3-shares':
                            await tap_post_action('share')
                            await tap_word('persona')
                            await tap_word('condividi', rightmost=True)
                            text, _, _, _ = await snapshot('share-completed')
                            check(prefix + '_composer_dismissed', '085' in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_contacts_read', '/api/native/contacts' in network['requests'])
                            check(prefix + '_one_share', network['requests'].count('/api/native/shares') == 1)
                            continue
                        if args.m3:
                            await tap_profile_tab()
                            if mode == 'm3-blocks':
                                await scroll_to('bloccati', 'before-block-list')
                                await tap_word('bloccati')
                                await tap_word('sblocca')
                                await tap_word('sblocca', last=True)
                                text, _, _, _ = await snapshot('unblocked')
                                check(prefix + '_block_removed', 'non hai account bloccati' in text)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(prefix + '_current_run', network.get('run_id') == run_id)
                                check(prefix + '_one_unblock', network['requests'].count('/api/native/relationship') == 1)
                            else:
                                await scroll_to('notifiche', 'before-notifications')
                                await tap_word('notifiche')
                                link, content, endpoint = {
                                    'm3-alerts': ('evento', 'luogo sintetico', 'event?id='),
                                    'm3-group-link': ('gruppo', 'gruppo sintetico', 'chat/group?id='),
                                    'm3-chat-link': ('conversazione', 'conferma', 'chat/thread?'),
                                }[mode]
                                await scroll_to('apri ' + link, 'before-notification-link')
                                await tap_word(link, last=True)
                                text, _, _, _ = await snapshot('notification-destination')
                                check(prefix + '_destination_opened', content in text)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(prefix + '_current_run', network.get('run_id') == run_id)
                                check(prefix + '_destination_read', any(
                                    path.startswith('/api/native/' + endpoint) for path in network['requests']))
                            continue
                        if args.chat_thread:
                            await tap_profile_tab()
                            await scroll_to('messaggi', 'before-messages', distance=.16)
                            await tap_word('messaggi')
                            await tap_word('persona')
                            text, _, _, _ = await snapshot('untrusted-thread')
                            check(prefix + '_text_hidden_before_confirmation', 'saluto cifrato' not in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_no_receipt_before_confirmation',
                                  '/api/native/chat/receipts' not in network['requests'])
                            await tap_word('conferma')
                            text, _, _, _ = await snapshot('trusted-thread')
                            check(prefix + '_decrypted', 'saluto cifrato di prova' in text)
                            if mode == 'chat-image':
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(prefix + '_no_image_prefetch', not any(
                                      path.startswith('/api/media?') for path in network['requests']))
                                await tap_word('immagine')
                                await snapshot('decrypted-image')
                                screenshot = args.output / (prefix + '-decrypted-image.png')
                                pixel = subprocess.run(
                                    ['magick', str(screenshot), '-gravity', 'center', '-crop', '70%x55%+0+0',
                                     '+repage', '-scale', '1x1!', '-format', '%[fx:g-r]', 'info:'],
                                    capture_output=True, check=True, timeout=10,
                                )
                                check(prefix + '_rendered_image', float(pixel.stdout) > .08)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(prefix + '_one_ciphertext_read', sum(
                                      path.startswith('/api/media?') for path in network['requests']) == 1)
                                continue
                            if mode == 'chat-manage':
                                check(prefix + '_timestamp_shown', bool(re.search(r'\b\d{1,2}:00\b', text)))
                                await tap_word('temporanei')
                                await tap_word('ora')
                                text, _, _, _ = await snapshot('timer-enabled')
                                check(prefix + '_timer_reloaded', 'nuovi messaggi' in text and re.search(r'\b1\s*ora\b', text))
                                await tap_word('persona', last=True, hold=.85)
                                await tap_word('elimina')
                                await tap_word('me')
                                text, _, _, _ = await snapshot('hidden-message')
                                check(prefix + '_deleted_for_self', 'saluto cifrato di prova' not in text)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                paths = network['requests']
                                check(prefix + '_one_timer_change', paths.count('/api/native/chat/settings') == 1)
                                check(prefix + '_one_deletion', paths.count('/api/native/chat/delete') == 1)
                                continue
                            if mode == 'chat-compose':
                                await scroll_to('campione', 'before-photo-compose')
                                await tap_word('campione')
                                await tap_word('invia')
                                await scroll_to('riprova', 'before-send-retry')
                                await tap_word('riprova')
                                text, _, _, _ = await snapshot('retried-photo')
                                check(prefix + '_photo_delivered', 'consegnato' in text)
                                await scroll_to('immagine', 'before-opening-sent-photo')
                                await tap_word('immagine')
                                await snapshot('opened-sent-photo')
                                screenshot = args.output / (prefix + '-opened-sent-photo.png')
                                pixel = subprocess.run(
                                    ['magick', str(screenshot), '-gravity', 'center', '-crop', '85%x75%+0+0',
                                     '+repage', '-scale', '1x1!', '-format', '%[fx:g-r]', 'info:'],
                                    capture_output=True, check=True, timeout=10,
                                )
                                check(prefix + '_sent_photo_decrypted', float(pixel.stdout) > .025)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                paths = network['requests']
                                check(prefix + '_reused_uploaded_attachment', paths.count('/api/native/upload') == 1)
                                check(prefix + '_retried_once', paths.count('/api/native/chat/thread') == 2)
                                continue
                            await tap_word('messaggio')
                            await type_fixture_text('ciao')
                            await tap_word('invia')
                            text, _, _, _ = await snapshot('sent-thread')
                            check(prefix + '_sent_and_decrypted', 'ciao' in text and 'saluto cifrato' in text)
                            check(prefix + '_delivery_shown', 'consegnato' in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = network['requests']
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_one_visible_receipt', paths.count('/api/native/chat/receipts') == 1)
                            check(prefix + '_sent_once_and_reread', paths.count('/api/native/chat/thread') == 1
                                  and sum(path.startswith('/api/native/chat/thread?') for path in paths) == 2)
                            continue
                        if args.chat_device:
                            await tap_profile_tab()
                            await scroll_to('messaggi', 'before-messages', distance=.16)
                            await tap_word('messaggi')
                            await tap_word('registra', last=True)
                            text, _, _, _ = await snapshot('registered-device')
                            check(prefix + '_registered', 'iphone registrato' in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_one_public_registration', network['requests'].count('/api/native/chat/device') == 1)
                            continue
                        if args.chat_groups:
                            await tap_profile_tab()
                            await tap_word('gruppi')
                            await tap_word('inviti')
                            text, _, _, _ = await snapshot('group-invitation')
                            check(prefix + '_invited', 'ospite sintetico' in text)
                            await tap_word('accetta')
                            await tap_word('gruppi', last=True)
                            text, _, _, _ = await snapshot('joined-group')
                            check(prefix + '_joined', 'percorsi' in text)
                            await tap_word('nuovo')
                            await tap_word('nome')
                            await type_fixture_text('forum')
                            await tap_word('crea')
                            text, _, _, _ = await snapshot('created-group')
                            check(prefix + '_created', 'forum' in text and 'amministratore' in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = network['requests']
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_two_group_writes', paths.count('/api/native/chat/groups') == 2)
                            continue
                        if args.circles:
                            await tap_profile_tab()
                            await tap_word('cerchie')
                            text, _, _, _ = await snapshot('circle-invitation')
                            check(prefix + '_invited', 'invito ricevuto' in text and 'camminate' in text)
                            await tap_word('accetta')
                            await tap_word('camminate')
                            text, _, _, _ = await snapshot('circle-posts')
                            check(prefix + '_private_post', bool(re.search(r'post riservato ai memb[ir]+', text)))
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = network['requests']
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_acceptance_and_posts', paths.count('/api/native/circles') == 3
                                  and sum(path.startswith('/api/native/circles/posts?id=') for path in paths) == 1)
                            continue
                        if args.feed_ui:
                            text, _, width, height = await snapshot('icon-feed')
                            check(prefix + '_no_text_actions', all(word not in text for word in
                                  ('mostra commenti', 'salva post', 'reazione privata')))
                            if mode == 'feed-avatar':
                                x, y = round(width * .75), round(height * .927)
                                file = args.output / (prefix + '-icon-feed.png')
                                pixel = subprocess.run(
                                    ['magick', str(file), '-crop', f'6x6+{x - 3}+{y - 3}',
                                     '+repage', '-scale', '1x1!', '-format', '%[fx:g-r]', 'info:'],
                                    capture_output=True, check=True, timeout=10,
                                )
                                check(prefix + '_photo_in_tab', float(pixel.stdout) > .10)
                                await tap_profile_tab()
                                text = await scroll_to('foto profilo', 'own-profile', distance=.18)
                                check(prefix + '_profile_tab_opens', 'foto profilo' in text)
                            else:
                                check(prefix + '_first_caption', 'didascalia uno' in text)
                                await snapshot('before-carousel-swipe')
                                y = round(65535 * .66)
                                start, end = round(65535 * .82), round(65535 * .18)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, start, y)
                                for step in range(1, 13):
                                    x = round(start + (end - start) * step / 12)
                                    await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, x, y)
                                    await asyncio.sleep(.025)
                                await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, end, y)
                                await asyncio.sleep(.6)
                                text, _, _, _ = await snapshot('carousel-second')
                                check(prefix + '_next_caption', 'didascalia due' in text and 'didascalia uno' not in text)
                            continue
                        if args.collaboration:
                            if mode.startswith('album-invitations'):
                                await tap_profile_tab()
                                await tap_word('album')
                                text, _, _, _ = await snapshot('invitation')
                                check(prefix + '_inviter', 'ospite sintetico' in text)
                                reject = mode.endswith('-reject')
                                await tap_word('rifiuta' if reject else 'accetta')
                                text, _, _, _ = await snapshot('responded')
                                response = 'invito rifiutato' if reject else 'invito accettato'
                                check(prefix + '_responded', response in text and 'non hai inviti' in text)
                                endpoint = '/api/native/album-invitations'
                            else:
                                await tap_post_action('album')
                                await tap_word('collaboratori')
                                await tap_word('gestisci')
                                await tap_word('permessi')
                                await tap_word('aggiungere', switch=True)
                                await tap_word('salva')
                                for _ in range(5):
                                    text, _, _, _ = await snapshot('permissions-changed')
                                    if 'aggiunta foto disattivata' in text:
                                        break
                                    await asyncio.sleep(.5)
                                changed = 'aggiunta foto disattivata' in text
                                endpoint = '/api/native/post/album/collaborators'
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = network['requests']
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            invitations = mode.startswith('album-invitations')
                            expected = 3 if invitations else 1
                            check(prefix + '_write_and_refresh', paths.count(endpoint) == expected
                                  and (invitations or
                                       sum(path.startswith(endpoint + '?id=') for path in paths) == 2))
                            if not invitations:
                                check(prefix + '_changed', changed)
                            continue
                        if args.album:
                            await tap_post_action('album')
                            text, _, _, _ = await snapshot('album-first')
                            if args.contribute_album:
                                await tap_word('aggiungi')
                                await tap_word('sintetica')
                                await tap_word('aggiungi', last=True)
                                text = await scroll_to('contributo sintetico', 'after-add')
                                check(prefix + '_photo_added', 'contributo sintetico' in text)
                                await tap_word('rimuovi')
                                await tap_word('rimuovi', dialog=True)
                                text, _, _, _ = await snapshot('after-removal')
                                check(prefix + '_photo_removed', 'contributo sintetico' not in text and 'prima foto sintetica' in text)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                paths = network['requests']
                                check(prefix + '_current_run', network.get('run_id') == run_id)
                                check(prefix + '_one_upload_add_remove', all(paths.count(path) == 1 for path in
                                      ['/api/native/upload', '/api/native/post/album/add', '/api/native/post/album/remove']))
                                continue
                            if args.close_album:
                                check(prefix + '_open', 'prima foto sintetica' in text and 'chiudi album' in text)
                                await tap_word('chiudi')
                                await tap_word('definitivamente')
                                text, _, _, _ = await snapshot('after-close')
                                check(prefix + '_closed_with_existing_photo', 'album chiuso' in text and 'prima foto sintetica' in text)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                paths = network['requests']
                                endpoint = '/api/native/post/album/close'
                                check(prefix + '_current_run', network.get('run_id') == run_id)
                                check(prefix + '_one_close_and_reread', paths.count(endpoint) == 1
                                      and any(path.startswith('/api/native/post/album?id=') for path in paths[paths.index(endpoint) + 1:]))
                                continue
                            check(prefix + '_first_and_closed', 'prima foto sintetica' in text and 'album chiuso' in text)
                            await tap_word('carica')
                            text = await scroll_to('seconda foto sintetica', 'album-next')
                            check(prefix + '_second_photo', 'seconda foto sintetica' in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = network['requests']
                            endpoint = '/api/native/post/album'
                            pages = [path for path in paths if path.startswith(endpoint + '?id=')]
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_two_pages', len(pages) == 2 and 'item_id=' in pages[1])
                            check(prefix + '_private_media', sum(path.startswith('/api/media?path=album-fixture') for path in paths) == 2)
                            continue
                        if args.search:
                            await tap_word('cerca')
                            await tap_word('testo')
                            await type_fixture_text('collaudo')
                            _, words, _, height = await snapshot('search-draft')
                            check(prefix + '_query_entered', any(
                                word['text'].strip().lower().rstrip('|') == 'collaudo' and
                                height * .17 < int(word['top']) < height * .5 for word in words
                            ))
                            await tap_word('cerca', last=True)
                            text, _, _, _ = await snapshot('search-results')
                            check(prefix + '_results', 'post collaudo 085' in text)
                            await scroll_to('carica altri risultati', 'before-search-scroll')
                            await tap_word('carica')
                            text = await scroll_to('post collaudo 083', 'search-next')
                            check(prefix + '_next_page', 'post collaudo 083' in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = [path for path in network['requests'] if path.startswith('/api/native/search?')]
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_explicit_and_paged', len(paths) == 2 and 'q=collaudo' in paths[0]
                                  and 'post_id=' in paths[1])
                            continue
                        if args.poll:
                            await tap_word('apri')
                            content, _, _, _ = await snapshot('ballot')
                            check(prefix + '_choices_without_totals', 'mare' in content and 'montagna' in content
                                  and '100%' not in content and 'hai votato' not in content)
                            await tap_word('mare')
                            content, _, _, _ = await snapshot('voted')
                            check(prefix + '_result', 'hai votato' in content and '100%' in content)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            paths = network['requests']
                            endpoint = '/api/native/post/poll'
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_one_vote_and_reread', paths.count(endpoint) == 1
                                  and any(path.startswith(endpoint + '?id=') for path in paths[paths.index(endpoint) + 1:]))
                            continue
                        if args.reactions:
                            await tap_post_action('reaction')
                            await tap_post_action('reaction-menu')
                            await tap_word('cuore')
                            await tap_post_action('reaction-menu')
                            content, _, _, _ = await snapshot('selected-reaction')
                            check(prefix + '_selected', 'rimuovi reazione' in content)
                            await tap_word('rimuovi')
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_two_writes', network['requests'].count('/api/native/post/reaction') == 2)
                            continue
                        if args.saved:
                            await tap_post_action('bookmark')
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_save_requested', network.get('run_id') == run_id
                                  and network['requests'].count('/api/native/saved') == 1)
                            await tap_profile_tab()
                            await tap_word('salvati')
                            content, _, _, _ = await snapshot('archive')
                            check(prefix + '_shows_post', 'post collaudo 085' in content)
                            await tap_post_action('bookmark')
                            content, _, _, _ = await snapshot('after-remove')
                            check(prefix + '_empty', 'non hai ancora salvato post' in content)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_two_writes_and_two_reads', network['requests'].count('/api/native/saved') == 4)
                            continue
                        if args.comments:
                            await tap_post_action('comments')
                            content, _, _, _ = await snapshot('comments-open')
                            check(prefix + '_first_page', 'commento sintetico' in content)
                            await tap_word('carica')
                            await tap_post_action('comments')
                            content, _, _, _ = await snapshot('comments-closed')
                            check(prefix + '_closed', 'commento sintetico' not in content)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            paths = [path for path in network['requests'] if path.startswith('/api/native/post/comments?')]
                            check(prefix + '_two_pages', len(paths) == 2 and 'comment_id=' in paths[1])
                            if args.write_comment:
                                await tap_post_action('comments')
                                await tap_word('scrivi')
                                await type_fixture_text('prova')
                                content, _, _, _ = await snapshot('draft')
                                check(prefix + '_draft', 'prova' in content)
                                await tap_word('invia')
                                content, _, _, _ = await snapshot('after-send')
                                check(prefix + '_draft_cleared', 'scrivi un commento' in content)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                paths = network['requests']
                                endpoint = '/api/native/post/comments'
                                check(prefix + '_one_write', paths.count(endpoint) == 1)
                                check(prefix + '_reload_after_write', any(path.startswith(endpoint + '?id=') for path in paths[paths.index(endpoint) + 1:]))
                            continue
                        if args.relationships:
                            await snapshot('before-profile-tab')
                            # Right tab in the observed two-tab portrait fixture; no OCR of low-contrast system labels.
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_CONTACT, 49151, 61000)
                            await asyncio.sleep(.05)
                            await hid.send_touchscreen(TOUCHSCREEN_STATE_RELEASE, 49151, 61000)
                            await asyncio.sleep(.5)
                            await tap_word('richieste')
                            text, _, _, _ = await snapshot('requests')
                            check(prefix + '_incoming_list', 'persona sintetica' in text)
                            await tap_word('persona')
                            text, _, _, _ = await snapshot('opened')
                            check(prefix + '_incoming_pending', 'ha chiesto di seguirti' in text)
                            if mode == 'relationships-reject':
                                await tap_word('rifiuta')
                                text, _, _, _ = await snapshot('rejected')
                                check(prefix + '_rejected', 'ha chiesto di seguirti' not in text)
                                await tap_word('back')
                                text, _, _, _ = await snapshot('requests-empty')
                                check(prefix + '_no_phantom_request', 'non hai richieste' in text)
                            elif mode == 'relationships-lost':
                                await tap_word('segui')
                                text, _, _, _ = await snapshot('uncertain')
                                check(prefix + '_uncertain_blocks_write', 'rileggi relazione' in text and 'potrebbe essere riuscita' in text)
                                async with await HouseArrestService.create(lockdown, bundle) as files:
                                    network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                                check(prefix + '_only_one_write', network['requests'].count('/api/native/relationship') == 1)
                                await tap_word('rileggi', last=True)
                                text, _, _, _ = await snapshot('reconciled')
                                check(prefix + '_reconciled', 'richiesta inviata' in text and 'potrebbe essere riuscita' not in text)
                                await tap_word('annulla')
                                text, _, _, _ = await snapshot('cancelled')
                                check(prefix + '_cancelled', 'richiesta inviata' not in text)
                            else:
                                await tap_word('accetta')
                                text, _, _, _ = await snapshot('accepted')
                                check(prefix + '_accepted', re.search(r'\bti\s*segue\b', text) and 'ha chiesto di seguirti' not in text)
                                await tap_word('segui')
                                text, _, _, _ = await snapshot('following')
                                if mode == 'relationships-public':
                                    check(prefix + '_following_public', 'smetti di seguire' in text)
                                    await tap_word('smetti')
                                    await snapshot('unfollow-confirmation')
                                    await tap_word('conferma')
                                else:
                                    check(prefix + '_private_pending', 'richiesta inviata' in text)
                                    await tap_word('annulla')
                                text, _, _, _ = await snapshot('unfollowed')
                                check(prefix + '_outgoing_removed', 'richiesta inviata' not in text and 'smetti di seguire' not in text)
                                await tap_word('blocca')
                                await snapshot('block-confirmation')
                                await tap_word('blocca', action_sheet=True, last=True)
                                text, _, _, _ = await snapshot('blocked')
                                check(prefix + '_blocked', 'hai bloccato questo profilo' in text and 'biografia sintetica' not in text)
                                async with AccessibilityAudit(rsd) as ax:
                                    original_size = next(s.value for s in await ax.settings() if s.key == 'DYNAMIC_TYPE')
                                    try:
                                        await set_dynamic_type(ax, 1.0)
                                        text, _, _, _ = await snapshot('blocked-maximum-text')
                                        check(prefix + '_maximum_text_control', 'sblocca' in text)
                                    finally:
                                        await set_dynamic_type(ax, original_size)
                                        check(prefix + '_text_restored', True)
                                await tap_word('sblocca')
                                text, _, _, _ = await snapshot('unblocked')
                                check(prefix + '_unblocked_without_restoring_follows', 'hai bloccato' not in text and not re.search(r'\bti\s*segue\b', text) and 'smetti di seguire' not in text)
                            async with await HouseArrestService.create(lockdown, bundle) as files:
                                network = json.loads(await files.get_file_contents('/Documents/m2-ui-network.json'))
                            check(prefix + '_current_run', network.get('run_id') == run_id)
                            check(prefix + '_no_content_writes', not any(p.startswith('/api/native/post') or p.startswith('/api/native/upload') for p in network['requests']))
                            continue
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
                                text = await scroll_to('tutti i post visibili', 'all-posts')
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
                            for attempt in range(2):
                                try:
                                    async with AppServiceService(rsd) as service:
                                        await asyncio.wait_for(service.launch_application(bundle), 30)
                                    report['normal_launch_restored'] = True
                                    break
                                except Exception as error:
                                    if attempt or not any(code in str(error) for code in ('code 10002', 'code 10004')):
                                        raise
                                    await asyncio.sleep(1)
                        finally:
                            if not report['settings_restored'] or not report['normal_launch_restored']:
                                report['status'] = 'failed'
                            (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--case', action='append', help='Run only a named case within the selected suite')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--m3', action='store_true', help='Exercise synthetic blocked accounts and notification destinations')
    mode.add_argument('--chat-thread', action='store_true', help='Exercise a synthetic direct encrypted thread')
    mode.add_argument('--chat-device', action='store_true', help='Exercise the protected synthetic chat identity')
    mode.add_argument('--chat-groups', action='store_true', help='Exercise synthetic group creation and invitations')
    mode.add_argument('--circles', action='store_true', help='Exercise synthetic circle invitations and posts')
    mode.add_argument('--feed-ui', action='store_true', help='Exercise the icon toolbar, avatar and carousel')
    mode.add_argument('--collaboration', action='store_true', help='Exercise synthetic album invitations and permissions')
    mode.add_argument('--album', action='store_true', help='Exercise synthetic collaborative albums')
    mode.add_argument('--search', action='store_true', help='Exercise synthetic post search')
    mode.add_argument('--poll', action='store_true', help='Exercise synthetic poll voting')
    mode.add_argument('--reactions', action='store_true', help='Exercise synthetic private post reactions')
    mode.add_argument('--saved', action='store_true', help='Exercise synthetic saved posts')
    mode.add_argument('--comments', action='store_true', help='Exercise synthetic post comments')
    parser.add_argument('--write-comment', action='store_true', help='Also send one comment to the local fixture')
    mode.add_argument('--relationships', action='store_true', help='Exercise synthetic follow/request/block flows instead of read-only profiles')
    parser.add_argument('--output', type=Path, default=Path('.impeccable/review/person-profile'))
    album_action = parser.add_mutually_exclusive_group()
    album_action.add_argument('--contribute-album', action='store_true', help='Exercise adding and removing a local fixture image')
    album_action.add_argument('--close-album', action='store_true', help='Also exercise owner-only album closure in the fixture')
    args = parser.parse_args()
    if args.write_comment and not args.comments:
        parser.error('--write-comment requires --comments')
    if (args.close_album or args.contribute_album) and not args.album:
        parser.error('Album actions require --album')
    asyncio.run(run(args))
