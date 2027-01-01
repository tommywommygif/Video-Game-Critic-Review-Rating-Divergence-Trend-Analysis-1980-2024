"""Stream the upstream download to UTF-8 CSV and confirm every field round-trips."""
from pathlib import Path
from tempfile import TemporaryDirectory

import pyarrow.csv as csv
import pyarrow.parquet as pq

REVISION = "d9f5c486875b6309255b5fb10709480ace0eede7"


def convert(source, target):
    parquet = pq.ParquetFile(source)
    schema = parquet.schema_arrow.remove_metadata()
    tmp = target.with_suffix(".csv.partial")
    with tmp.open("wb") as destination, csv.CSVWriter(destination, schema) as writer:
        for batch in parquet.iter_batches(batch_size=2048):
            writer.write_batch(batch)
    with tmp.open("rb") as stream:
        total = verify(parquet, schema, stream)
    parquet.close()
    tmp.replace(target)
    print(f"Verified {target.name}: {total:,} rows, {len(schema)} columns", flush=True)


def verify(parquet, schema, stream):
    reader = csv.open_csv(
        stream, read_options=csv.ReadOptions(block_size=16 << 20),
        parse_options=csv.ParseOptions(newlines_in_values=True),
        convert_options=csv.ConvertOptions(column_types=schema, null_values=[""],
            strings_can_be_null=True, quoted_strings_can_be_null=False),
    )
    if reader.schema != schema:
        raise ValueError("CSV schema mismatch")
    pending = None
    total = 0
    for original in parquet.iter_batches(batch_size=2048):
        while len(original):
            if pending is None or not len(pending):
                pending = next(reader)
            n = min(len(original), len(pending))
            a, b = original.slice(0,n), pending.slice(0,n)
            if not a.equals(b):
                bad = [f for f,x,y in zip(schema.names,a.columns,b.columns) if not x.equals(y)]
                raise ValueError(f"Mismatch after {total} records in {bad}")
            original, pending = original.slice(n), pending.slice(n)
            total += n
    if len(pending) or next(reader, None) is not None or total != parquet.metadata.num_rows:
        raise ValueError("CSV row count mismatch")
    reader.close()
    return total


def fetch_source(target):
    from huggingface_hub import hf_hub_download

    with TemporaryDirectory() as tmp:
        source = hf_hub_download("atalaydenknalbant/video-games-dataset",
                                 "videogames_data.parquet", repo_type="dataset",
                                 revision=REVISION, local_dir=tmp)
        convert(Path(source), target)
