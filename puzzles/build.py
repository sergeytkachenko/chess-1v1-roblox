import csv
import pathlib
import sys

OUTPUT = pathlib.Path(__file__).resolve().parent.parent / "src/server/PuzzleData.lua"
EASIEST, HARDEST, BAND = 600, 2400, 100
EASY_UNTIL, EASY_COUNT, HARD_COUNT = 1500, 180, 90
MAX_PLIES = 6
MAX_CHARACTERS = 195_000


def quality(row):
    return int(row["Popularity"]), int(row["NbPlays"])


def needs_underpromotion(row):
    return any(move[4:] not in ("", "q") for move in row["Moves"].split()[1::2])


def suitable(row):
    if None in row.values() or not row["Rating"].isdigit():
        return False
    rating, plies = int(row["Rating"]), len(row["Moves"].split())
    return (
        EASIEST <= rating < HARDEST
        and plies <= MAX_PLIES
        and not needs_underpromotion(row)
        and int(row["RatingDeviation"]) <= 90
        and int(row["Popularity"]) >= 85
        and int(row["NbPlays"]) >= 500
    )


def choose(rows):
    bands = {}
    for row in filter(suitable, rows):
        bands.setdefault(int(row["Rating"]) // BAND, []).append(row)
    for band in sorted(bands):
        count = EASY_COUNT if band * BAND < EASY_UNTIL else HARD_COUNT
        yield from sorted(bands[band], key=quality, reverse=True)[:count]


def line(row):
    position = " ".join(row["FEN"].split()[:4])
    return f"{row['Rating']}|{position}|{row['Moves']}"


def main():
    source = open(sys.argv[1], newline="", encoding="utf-8") if len(sys.argv) > 1 else sys.stdin
    chosen = sorted(choose(csv.DictReader(source)), key=lambda row: (int(row["Rating"]), row["PuzzleId"]))
    text = "return [[\n" + "\n".join(map(line, chosen)) + "\n]]\n"
    if len(text) > MAX_CHARACTERS:
        sys.exit(f"{len(text)} characters do not fit into one script")
    OUTPUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"{len(chosen)} puzzles, {len(text)} characters")


main()
