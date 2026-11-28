-- ═══════════════════════════════════════════════════════════════════════════
--  PASO 6 · EL CLIENTE CAMBIA SU FECHA LÍMITE
--
--  Correr esto una sola vez en Supabase → SQL Editor → New query → Run.
--  Se puede correr varias veces sin romper nada.
--
--  Qué hace: agrega UNA función nueva. No toca tablas, ni permisos que ya
--  existen, ni datos guardados.
--
--  La función deja que los novios cambien la fecha límite para confirmar,
--  y nada más:
--    · solo la de SU boda (la de otro cliente, no)
--    · solo si vos le activaste "Fecha límite" en Ajustes
--    · solo la fecha: no pueden prender ni apagar ninguna otra función
-- ═══════════════════════════════════════════════════════════════════════════

create or replace function public.cambiar_fecha_limite(la_boda uuid, nueva_fecha date)
returns jsonb
language plpgsql volatile security definer set search_path = public
as $$
declare
  actuales jsonb;
begin
  if nueva_fecha is null then
    raise exception 'Elegí una fecha.';
  end if;

  -- El super puede en cualquier boda; el cliente, solo en la suya.
  if not (public.soy_super() or la_boda = public.mi_boda()) then
    raise exception 'No tenés permiso para cambiar esta boda.';
  end if;

  select b.funciones into actuales from public.bodas b where b.id = la_boda;
  if not found then
    raise exception 'La boda no existe.';
  end if;

  if coalesce((actuales->>'limite')::boolean, false) is not true then
    raise exception 'Esta boda no tiene la fecha límite activada.';
  end if;

  -- Se cambia SOLO la fecha; el resto de las funciones queda como estaba.
  update public.bodas b
     set funciones = jsonb_set(actuales, '{fecha_limite}', to_jsonb(nueva_fecha::text))
   where b.id = la_boda;

  return jsonb_set(actuales, '{fecha_limite}', to_jsonb(nueva_fecha::text));
end;
$$;

revoke all on function public.cambiar_fecha_limite(uuid, date) from public;
revoke all on function public.cambiar_fecha_limite(uuid, date) from anon;
grant execute on function public.cambiar_fecha_limite(uuid, date) to authenticated;
