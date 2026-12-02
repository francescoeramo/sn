import { createPublicKey } from 'node:crypto';
import { publicDeviceInput } from '@/lib/core/rules';
import { ApiError, checked, type identityFrom } from '@/lib/server/supabase';

type Identity = Awaited<ReturnType<typeof identityFrom>>;

export async function registerNativeChatDevice({ db, user }: Identity, input: unknown) {
  const value = publicDeviceInput.strict().parse(input);
  if (value.user_id !== user.id) throw new ApiError('Accesso negato.', 403);
  const { x, y } = value.public_key;
  try {
    createPublicKey({ format: 'jwk', key: value.public_key });
  } catch {
    throw new ApiError('Chiave pubblica non valida.', 400);
  }

  const storedDevice = async () => checked(await db.from('chat_devices')
    .select('public_key').eq('id', value.id).eq('user_id', user.id).maybeSingle());
  let existing = await storedDevice();
  if (!existing) {
    checked(await db.from('chat_devices').upsert(value, { onConflict: 'id', ignoreDuplicates: true }));
    existing = await storedDevice();
  }
  if (!existing || existing.public_key.x !== x || existing.public_key.y !== y) {
    throw new ApiError('La chiave registrata per questo dispositivo è diversa.', 409);
  }
}
