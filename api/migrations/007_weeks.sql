-- Edvoy weeks: Saturday to Friday, numbered within the calendar year. Week 1
-- runs from 1 January to the first Friday, every Saturday starts the next
-- week, and the last week ends on 31 December, so the weeks at either end of
-- a year can be short. A year has 53 of them (54 in a leap year that starts
-- on a Friday, none of them between 2020 and 2030). Dashboards read the
-- week a date is in, and its twin last year, from here.

create table if not exists store.weeks (
  year    smallint not null,
  week    smallint not null,
  starts  date     not null,
  ends    date     not null,
  primary key (year, week)
);

create index if not exists weeks_span on store.weeks (starts, ends);

-- days since the last Saturday on 1 January (dow: Sunday 0 .. Saturday 6),
-- plus the day of the year, in sevens, is the week
insert into store.weeks (year, week, starts, ends)
select extract(year from d)::smallint,
       ((extract(doy from d)::int - 1
         + (extract(dow from date_trunc('year', d))::int + 1) % 7) / 7 + 1)::smallint as week,
       min(d)::date, max(d)::date
  from generate_series(date '2020-01-01', date '2030-12-31', interval '1 day') d
 group by 1, 2
on conflict (year, week) do nothing;
