# Databricks notebook source
# /// script
# [tool.databricks.environment]
# environment_version = "6"
# ///
# Write the cell-10 query results (tracks missing lyrics, top 100 by playcount)
# to a single parquet file: needLyrics.parquet
#
# Note: Spark's parquet writer cannot write directly into /Workspace on this
# workspace (Mkdirs failed), so collect the small LIMIT 100 result and write it
# locally with pyarrow. Requires Python-capable compute (not a SQL warehouse).

import os
import shutil

import pyarrow as pa
import pyarrow.parquet as pq

query = """
                         
select distinct artist, album, track_name, genre, ll.persistent_id
from ml.library_latest ll
join ml.library_playlist_snapshots lps on ll.persistent_id = lps.track_persistent_id and ll.library_snapshot_id = lps.library_snapshot_id
where 1=1
    and ll.lyrics is null
    --and lps.playlist_name = '% Added Past Year'
    --and ll.artist like '%Tribe Called Quest%'
    --and genre like '40%'
order by artist, album

"""

need_lyrics_df = spark.sql(query)

target_file = "/Workspace/Users/ben@concordbusinessservicesllc.com/MusicLibraryAnalysis/Files/needLyrics.parquet"
tmp_file = target_file + ".tmp"

rows = [r.asDict() for r in need_lyrics_df.collect()]

pa_types = {
    "int": pa.int32(), "string": pa.string(), "date": pa.date32(), "boolean": pa.bool_(),
}
schema = pa.schema([
    pa.field(f.name, pa_types[f.dataType.simpleString()], nullable=f.nullable)
    for f in need_lyrics_df.schema.fields
])

pq.write_table(pa.Table.from_pylist(rows, schema=schema), tmp_file)
shutil.move(tmp_file, target_file)  # replaces any existing file

print(f"Wrote {len(rows)} rows to {target_file}")

# COMMAND ----------

# DBTITLE 1,Cell 2
# MAGIC %skip
# MAGIC # Commit and push: the message is the fixed text plus two line feeds plus the
# MAGIC # value of the `query` variable from the cell above. (Shell cells cannot read
# MAGIC # Python variables, so this cell runs git via subprocess instead of %sh.)
# MAGIC import subprocess
# MAGIC
# MAGIC repo_dir = "/Workspace/Users/ben@concordbusinessservicesllc.com/MusicLibraryAnalysis"
# MAGIC commit_msg = "new needLyrics data file\n\n" + query
# MAGIC
# MAGIC def git(*args):
# MAGIC     proc = subprocess.run(["git", "-C", repo_dir, *args], capture_output=True, text=True)
# MAGIC     if (proc.stdout + proc.stderr).strip():
# MAGIC         print((proc.stdout + proc.stderr).strip())
# MAGIC     if proc.returncode != 0:
# MAGIC         raise RuntimeError(f"git {' '.join(args)} exited with code {proc.returncode}")
# MAGIC
# MAGIC git("add", "--all")
# MAGIC git("commit", "-m", commit_msg)
# MAGIC git("push")
# MAGIC