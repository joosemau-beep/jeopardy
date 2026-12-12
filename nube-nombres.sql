-- Jeopardy, cambio del 11-dic-2026 (pedido de Mau): equipo contra equipo y cada columna con el nombre de quien la escribió.
-- Va encima de nube.sql y nube-juego.sql (ya aplicados).
--  * jeopardy_jugadores guarda ahora el grupo de sus 3 preguntas.
--  * Los envíos de antes se ligan sin leer las preguntas: jeopardy_enviar guardó el nombre y sus 3 preguntas
--    en la misma transacción, así que comparten xmin. Solo se liga si hay exactamente un grupo con ese xmin.
--  * jeopardy_leer regresa además 'autores' (grupo -> nombre). 'jugadores' sigue igual, así la página vieja no se rompe.
begin;

alter table public.jeopardy_jugadores add column if not exists grupo uuid;

update public.jeopardy_jugadores j
   set grupo = (select p.grupo from public.jeopardy_preguntas p where p.xmin = j.xmin limit 1)
 where j.grupo is null
   and (select count(distinct p.grupo) from public.jeopardy_preguntas p where p.xmin = j.xmin) = 1;

create or replace function public.jeopardy_enviar(
  p_nombre text,
  p_facil text, p_facil_r text,
  p_media text, p_media_r text,
  p_dificil text, p_dificil_r text
) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare g uuid := gen_random_uuid();
begin
  insert into jeopardy_jugadores (nombre, grupo) values (btrim(p_nombre), g);
  insert into jeopardy_preguntas (grupo, nivel, pregunta, respuesta)
  select g, v.n, btrim(v.p), btrim(v.r)
  from (values (1, p_facil, p_facil_r), (2, p_media, p_media_r), (3, p_dificil, p_dificil_r)) v (n, p, r);
end $$;

create or replace function public.jeopardy_leer(p_clave text) returns jsonb
language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if not exists (select 1 from jeopardy_anfitrion where clave = p_clave) then
    raise exception 'llave no válida';
  end if;
  return jsonb_build_object(
    'preguntas', coalesce((select jsonb_agg(jsonb_build_object('g', grupo, 'n', nivel, 'p', pregunta, 'r', respuesta) order by random()) from jeopardy_preguntas), '[]'::jsonb),
    'jugadores', coalesce((select jsonb_agg(nombre order by random()) from jeopardy_jugadores), '[]'::jsonb),
    'autores', coalesce((select jsonb_object_agg(grupo, nombre) from jeopardy_jugadores where grupo is not null), '{}'::jsonb)
  );
end $$;

revoke execute on function public.jeopardy_enviar(text, text, text, text, text, text, text), public.jeopardy_leer(text) from public, anon, authenticated;
grant execute on function public.jeopardy_enviar(text, text, text, text, text, text, text), public.jeopardy_leer(text) to anon;

commit;
notify pgrst, 'reload schema';
