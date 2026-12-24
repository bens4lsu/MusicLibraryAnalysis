-- Databricks notebook source
SELECT *
FROM ml.library_latest ll
ORDER BY library_date DESC
LIMIT 100



-- COMMAND ----------

select count(*) from ml.library_latest

-- COMMAND ----------

-- anything missing from previous?
with ctedt as (
  select distinct library_date, dense_rank() over (order by library_date desc) as R
  from ml.library_snapshots
)
select *
from ml.library_snapshots ls
join ctedt c on ls.library_date = c.library_date and 2 = c.R
where not exists (
  select 1
  from ml.library_latest ll
  where ll.persistent_id = ls.persistent_id
)

-- COMMAND ----------

-- play counts since previous snapshot

select lscurr.track_name
  , lscurr.artist
  , lscurr.album
  , lscurr.playcount  - ifnull(lsprev.playcount, 0) as num_plays
  , lscurr.library_date
  , datediff(lscurr.library_date, lsprev.library_date) as num_days
from ml.library_snapshots lscurr
inner join ml.library_snapshot_meta c on lscurr.library_snapshot_id = c.library_snapshot_id and c.RankDESC = 1
left outer join ml.library_snapshots lsprev on lscurr.persistent_id = lsprev.persistent_id 
inner join ml.library_snapshot_meta c2 on lsprev.library_snapshot_id = c2.library_snapshot_id and c2.RankDESC = 2
where lscurr.playcount > ifnull(lsprev.playcount, 0)
order by lscurr.playcount  - ifnull(lsprev.playcount, 0) desc



-- COMMAND ----------

-- DBTITLE 1,Pct of Library Per Artist
with cteAG as (
    select artist
        , count(*) as c
    from workspace.ml.library_latest
    group by artist
)
, cteRank as (
    select cteag.*
        , c / sum(c) over (partition by (select null)) as pct
        , rank() over (order by c desc) as rank
    from cteag
)
, cteMain as (
    select cter.artist
        , cter.rank
        , c
        , cter.pct * 100 as pct
        , SUM(pct) OVER (ORDER BY rank ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) * 100 as cum
    from cterank cter
    order by c desc
)
-- select * from cteMain
select rank, c, count(*) as NumArtists, max(cum) as cum from ctemain group by rank, c

-- COMMAND ----------

select min(library_snapshot_id) from ml.library_snapshot_meta where library_snapshot_id > (select max(library_snapshot_id) from ml.library_snapshot_meta where year(library_date) < year(getdate()))

-- COMMAND ----------

-- play counts this year
with cteFirstSnapshotThisYear as (
  select min(library_snapshot_id) as library_snapshot_id
  from ml.library_snapshot_meta 
  where library_snapshot_id > (
    select max(library_snapshot_id) 
    from ml.library_snapshot_meta 
    where year(library_date) < year(getdate())
  )
)
select lscurr.track_name
  , lscurr.artist
  , lscurr.album
  , lscurr.playcount  - ifnull(lsprev.playcount, 0) as num_plays
  , lscurr.library_date
  , datediff(lscurr.library_date, lsprev.library_date) as num_days
from ml.library_snapshots lscurr
inner join ml.library_snapshot_meta c on lscurr.library_snapshot_id = c.library_snapshot_id and c.RankDESC = 1
left outer join ml.library_snapshots lsprev on lscurr.persistent_id = lsprev.persistent_id 
inner join ctefirstsnapshotthisyear c2 on lsprev.library_snapshot_id = c2.library_snapshot_id 
where lscurr.playcount > ifnull(lsprev.playcount, 0)
order by lscurr.playcount  - ifnull(lsprev.playcount, 0) desc


-- COMMAND ----------

-- play counts this year
with cteFirstSnapshotThisYear as (
  select min(library_snapshot_id) as library_snapshot_id
  from ml.library_snapshot_meta 
  where library_snapshot_id > (
    select max(library_snapshot_id) 
    from ml.library_snapshot_meta 
    where year(library_date) < year(getdate())
  )
)
select lscurr.track_name
  , lscurr.artist
  , lscurr.album
  , lscurr.genre
  , lsprev.genre
  , lscurr.persistent_id
from ml.library_snapshots lscurr
inner join ml.library_snapshot_meta c on lscurr.library_snapshot_id = c.library_snapshot_id and c.RankDESC = 1
left outer join ml.library_snapshots lsprev on lscurr.persistent_id = lsprev.persistent_id 
inner join ctefirstsnapshotthisyear c2 on lsprev.library_snapshot_id = c2.library_snapshot_id 
where lscurr.genre not like '84%' 
    and lsprev.genre = 'Christmas'

-- COMMAND ----------

--select distinct library_date from ml.library_snapshots  order by library_date desc limit 1000

select * from ml.library_snapshots where library_date = '2026-10-03' and lower(artist) like 'miles%davis%'

-- COMMAND ----------

-- DBTITLE 1,Lyrics
select count(1)
from ml.library_latest
where checked and lyrics is  null



-- COMMAND ----------

select distinct artist, album, track_name, genre, ll.persistent_id
from ml.library_latest ll
join ml.library_playlist_snapshots lps on ll.persistent_id = lps.track_persistent_id and ll.library_snapshot_id = lps.library_snapshot_id
where 1=1
    and ll.lyrics is null
    and lps.playlist_name = '🎻 Folk/Traditional'
    --and ll.artist like '%Tribe Called Quest%'
    and genre like '40%'
order by artist, album

-- COMMAND ----------

-- DBTITLE 1,albums without years
with cte1 as (
    select album, artist, max(year) as year, count(*) as C
    from ml.library_latest
    where album != 'Top 1000 Pop Hits of the 80\'s'
    group by album, artist
) , cte2 as (
    select *
    from cte1
    where c >= 3
    and (year is null or year < 1900 or year > 2026)
)
select * from cte2

-- COMMAND ----------


with cte_main as (
    select playlist_name, 
        playlist_persistent_id, 
        count(1) as num_tracks,
        sum (case when lyrics is null then 1 else 0 end) as num_tracks_missing_lyrics,
        sum (case when lyrics is not null then 1 else 0 end) as num_tracks_with_lyrics

    from  workspace.ml.library_playlist_snapshots lps
    join workspace.ml.library_latest ll 
        on lps.track_persistent_id = ll.persistent_id and lps.library_snapshot_id = ll.library_snapshot_id
    where genre not like '80%'
    --where playlist_name = '% Highest Rated'
    group by playlist_name, playlist_persistent_id
    --with rollup
    having (playlist_name is null or playlist_persistent_id is not null)
)
select cte.*,
    num_tracks_missing_lyrics / num_tracks * 100 as pct_tracks_missing_lyrics,

    num_tracks_with_lyrics / num_tracks * 100 as pct_tracks_with_lyrics

from cte_main cte
order by num_tracks desc

limit 1000

-- COMMAND ----------


select *
from  workspace.ml.library_playlist_snapshots lps
join workspace.ml.library_latest ll 
    on lps.track_persistent_id = ll.persistent_id and lps.library_snapshot_id = ll.library_snapshot_id
where playlist_name = '% Highest Rated'
    and lyrics is null
order by album
limit 1000


-- COMMAND ----------

