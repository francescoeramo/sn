import { readLimited } from '@/lib/core/http';
import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;
const maxBytes = 65_536;
const noStore = { 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff' };

export async function nativeAvatar({ db }: Identity, id: string) {
  const avatar = checked(
    await db.from('profile_avatars').select('jpeg').eq('profile_id', id).maybeSingle(),
  );
  if (!avatar) return new Response(null, { status: 204, headers: noStore });
  const image = Uint8Array.from(Buffer.from(avatar.jpeg.slice(2), 'hex'));
  return new Response(image, {
    headers: { ...noStore, 'Content-Type': 'image/jpeg', 'Content-Length': String(image.length) },
  });
}

export async function setNativeAvatar({ db, user }: Identity, request: Request) {
  const mime = request.headers.get('content-type');
  if (mime !== 'image/jpeg') throw new ApiError('Serve una foto JPEG.', 415);
  const bytes = await readLimited(request, maxBytes);
  if (bytes.length < 5 || bytes[0] !== 0xff || bytes[1] !== 0xd8 || bytes[2] !== 0xff ||
      bytes.at(-2) !== 0xff || bytes.at(-1) !== 0xd9)
    throw new ApiError('Foto profilo non valida.', 400);
  checked(await db.from('profile_avatars').upsert({
    profile_id: user.id,
    jpeg: `\\x${Buffer.from(bytes).toString('hex')}`,
  }, { onConflict: 'profile_id' }));
}

export async function removeNativeAvatar({ db, user }: Identity) {
  checked(await db.from('profile_avatars').delete().eq('profile_id', user.id));
}
