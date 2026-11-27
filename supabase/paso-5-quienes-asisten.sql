-- ═══════════════════════════════════════════════════════════════════════════
--  PASO 5 · "QUIÉNES ASISTEN"
--
--  Correr esto una sola vez en Supabase → SQL Editor → New query → Run.
--  Se puede correr varias veces sin romper nada.
--
--  Qué cambia: la función que guarda la confirmación del invitado.
--    · Bodas SIN "Quiénes asisten" (todas las que ya existen): guardan
--      exactamente igual que antes, un nombre menos que los confirmados,
--      porque el titular se da por hecho.
--    · Bodas CON "Quiénes asisten": guardan un nombre por cada persona
--      confirmada, porque el titular puede no ir y mandar a otros.
--
--  No toca ninguna tabla ni ningún dato ya guardado. Solo reemplaza la
--  función, con el mismo nombre y los mismos permisos.
-- ═══════════════════════════════════════════════════════════════════════════

create or replace function public.confirmar_asistencia(
  codigo_buscado      text,
  asiste              boolean,
  cantidad            integer default null,
  acompanantes_nuevos text[]  default null
)
returns table (
  nombre       text,
  pases        integer,
  confirmado   boolean,
  asisten      integer,
  acompanantes text[],
  mesa         integer,
  funciones    jsonb
)
language plpgsql volatile security definer set search_path = public
as $$
declare
  fila     public.invitados%rowtype;
  permite  boolean;
  completa boolean;
  cuantos  integer;
  limpios  text[];
begin
  select i.* into fila from public.invitados i where i.codigo = codigo_buscado;
  if not found then
    return;  -- código inexistente: nada se toca y nada se devuelve
  end if;

  -- Si el cliente no contrató la confirmación, la función no hace nada.
  select coalesce((b.funciones->>'confirmacion')::boolean, false),
         coalesce((b.funciones->>'asistentes')::boolean, false)
    into permite, completa
  from public.bodas b where b.id = fila.boda_id and b.activa;

  if not coalesce(permite, false) then
    return query select * from public.buscar_invitado(codigo_buscado);
    return;
  end if;

  if asiste is not true then
    cuantos := 0;
    limpios := '{}';
  else
    cuantos := least(greatest(coalesce(cantidad, fila.pases), 1), fila.pases);

    select coalesce(array_agg(x), '{}') into limpios
    from (
      select btrim(n) as x
      from unnest(coalesce(acompanantes_nuevos, '{}'::text[])) as n
      where btrim(n) <> ''
    ) s;

    -- Con "Quiénes asisten": un nombre por persona confirmada.
    -- Sin ella (como siempre): un nombre menos, el titular ya cuenta.
    if coalesce(completa, false) then
      limpios := limpios[1:cuantos];
    else
      limpios := limpios[1:greatest(cuantos - 1, 0)];
    end if;
  end if;

  update public.invitados i
     set confirmado    = asiste,
         asisten       = cuantos,
         acompanantes  = limpios,
         confirmado_en = now()
   where i.id = fila.id;

  return query select * from public.buscar_invitado(codigo_buscado);
end;
$$;

revoke all on function public.confirmar_asistencia(text, boolean, int, text[]) from public;
grant execute on function public.confirmar_asistencia(text, boolean, int, text[]) to anon, authenticated;
