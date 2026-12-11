-- Jeopardy fase 2: el anfitrión lee las preguntas con su llave secreta (va en su link, juego.html#k=...).
-- Los amigos nunca pueden leerlas: sin la llave, jeopardy_leer falla.
-- Salen revueltas (order by random()): así el orden de guardado tampoco dice de quién son.
create table public.jeopardy_anfitrion (
  clave text primary key check (char_length(clave) >= 20)
);
alter table public.jeopardy_anfitrion enable row level security;
revoke all on public.jeopardy_anfitrion from anon, authenticated;

create function public.jeopardy_leer(p_clave text) returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  if not exists (select 1 from jeopardy_anfitrion where clave = p_clave) then
    raise exception 'llave no válida';
  end if;
  return jsonb_build_object(
    'preguntas', coalesce((select jsonb_agg(jsonb_build_object('g', grupo, 'n', nivel, 'p', pregunta, 'r', respuesta) order by random()) from jeopardy_preguntas), '[]'::jsonb),
    'jugadores', coalesce((select jsonb_agg(nombre order by random()) from jeopardy_jugadores), '[]'::jsonb)
  );
end $$;

revoke execute on function public.jeopardy_leer(text) from public, anon, authenticated;
grant execute on function public.jeopardy_leer(text) to anon;
notify pgrst, 'reload schema';
