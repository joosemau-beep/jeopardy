-- Jeopardy: cada quien manda su nombre y 3 preguntas (fácil, media, difícil).
-- Vive en la nube de Belugas, en tablas aparte: no toca nada del equipo.
-- El nombre y las preguntas van en tablas separadas (desde nube-nombres.sql el nombre guarda el grupo de sus preguntas).
-- Nadie entra directo a las tablas: la página solo puede llamar jeopardy_enviar (mandar, nunca leer).
-- ponytail: el orden en que se guardan las filas podría emparejar nombre y preguntas si alguien
-- lee la base con la llave de dueño; si hace falta, revolver al leer o borrar jugadores antes del juego.
create table public.jeopardy_jugadores (
  id uuid primary key default gen_random_uuid(),
  nombre text not null check (char_length(nombre) between 1 and 60)
);
create table public.jeopardy_preguntas (
  id uuid primary key default gen_random_uuid(),
  grupo uuid not null, -- las 3 de una misma persona juntas, sin decir de quién
  nivel smallint not null check (nivel in (1, 2, 3)), -- 1 fácil, 2 media, 3 difícil
  pregunta text not null check (char_length(pregunta) between 1 and 500),
  respuesta text not null check (char_length(respuesta) between 1 and 200)
);
alter table public.jeopardy_jugadores enable row level security;
alter table public.jeopardy_preguntas enable row level security;
revoke all on public.jeopardy_jugadores, public.jeopardy_preguntas from anon, authenticated;

create function public.jeopardy_enviar(
  p_nombre text,
  p_facil text, p_facil_r text,
  p_media text, p_media_r text,
  p_dificil text, p_dificil_r text
) returns void
language plpgsql security definer set search_path = public
as $$
declare g uuid := gen_random_uuid();
begin
  insert into jeopardy_jugadores (nombre) values (btrim(p_nombre));
  insert into jeopardy_preguntas (grupo, nivel, pregunta, respuesta)
  select g, v.n, btrim(v.p), btrim(v.r)
  from (values (1, p_facil, p_facil_r), (2, p_media, p_media_r), (3, p_dificil, p_dificil_r)) v (n, p, r);
end $$;

revoke execute on function public.jeopardy_enviar(text, text, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.jeopardy_enviar(text, text, text, text, text, text, text) to anon;
notify pgrst, 'reload schema';
