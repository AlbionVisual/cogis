import gzip
import os
import sys
import time


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "dump/cogis-stim-06-05"
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "cogis"
    sample_mb = int(sys.argv[3]) if len(sys.argv) > 3 else 5

    os.makedirs(out_dir, exist_ok=True)

    schema_out = os.path.join(out_dir, "schema.sql")
    data_out = os.path.join(out_dir, "data-head.sql")
    limit_bytes = sample_mb * 1024 * 1024

    in_copy = False
    started_data = False
    data_bytes = 0
    out_bytes = 0
    line_no = 0
    last_print_t = 0.0
    last_out_bytes = 0

    t0 = time.time()

    with gzip.open(src, "rb") as f, open(schema_out, "wb") as s, open(data_out, "wb") as d:
        for line in f:
            line_no += 1
            out_bytes += len(line)

            if in_copy:
                if line == b"\\\\.\n":
                    in_copy = False
                else:
                    if data_bytes < limit_bytes:
                        take = min(len(line), limit_bytes - data_bytes)
                        d.write(line[:take])
                        data_bytes += take
                now = time.time()
                if now - last_print_t >= 1.0:
                    dt = now - t0
                    mb = out_bytes / (1024 * 1024)
                    rate = 0.0
                    if now > last_print_t:
                        rate = (out_bytes - last_out_bytes) / (1024 * 1024) / max(0.001, now - last_print_t)
                    print("lines", line_no, "out_mb", int(mb), "mb_s", round(rate, 1), "data_bytes", data_bytes, "of", limit_bytes, "seconds", int(dt))
                    last_print_t = now
                    last_out_bytes = out_bytes
                continue

            if line.startswith(b"COPY ") and line.rstrip().endswith(b"FROM stdin;"):
                in_copy = True
                if limit_bytes > 0 and not started_data:
                    d.write(line)
                    started_data = True
                continue

            s.write(line)

            now = time.time()
            if now - last_print_t >= 1.0:
                dt = now - t0
                mb = out_bytes / (1024 * 1024)
                rate = 0.0
                if now > last_print_t:
                    rate = (out_bytes - last_out_bytes) / (1024 * 1024) / max(0.001, now - last_print_t)
                print("lines", line_no, "out_mb", int(mb), "mb_s", round(rate, 1), "data_bytes", data_bytes, "of", limit_bytes, "seconds", int(dt))
                last_print_t = now
                last_out_bytes = out_bytes

    print("schema", schema_out)
    print("data", data_out, "bytes", data_bytes)
    if limit_bytes > 0:
        with open(data_out, "rb") as d:
            first = d.readline()
        if first and not first.startswith(b"COPY "):
            print("bad_data_head_first_line", first[:120])
            sys.exit(2)


if __name__ == "__main__":
    main()

