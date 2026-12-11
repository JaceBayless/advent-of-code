# advent-of-code

Ruby solutions, laid out as `YEAR/day_DD/part_{a,b}.rb` with `input.txt` / `input_test.txt` alongside.

## Setup

```sh
bundle install
# Optional, for automatic input downloads: your adventofcode.com "session" cookie
mkdir -p ~/.config/aoc && pbpaste > ~/.config/aoc/session   # or export AOC_SESSION=...
```

## Usage

```sh
ruby run.rb new              # scaffold today's puzzle (or: ruby run.rb new 2026 1)
ruby run.rb fetch 2026 1     # download input.txt for an existing day
ruby run.rb list             # solved days per year with their saved benchmark times

ruby run.rb                  # watch + run the latest day (part b once you've started it)
ruby run.rb -t               # ...against input_test.txt
ruby run.rb 2026 1 b         # a specific day/part
ruby run.rb 2026/day_01/part_a.rb -o   # run once, no watching
```

`new` creates near-empty `part_a.rb` and `part_b.rb`, guesses `input_test.txt` from the puzzle's first example,
and downloads `input.txt` if a session cookie is available.

In watch mode the solution reruns whenever a `.rb`/`.txt` file in the day directory or `lib/` changes.
Keys: `enter` rerun, `t` toggle test input, `a`/`b` switch part, `q` quit.

Each run happens in a forked process, so state doesn't leak between runs and a crash doesn't kill the watcher.
Timings from real-input runs are saved to `part_X.rb.benchmark`; `list` shows them, with `-` for parts that have none.
A day counts as solved if a part file has changed from the template or has a benchmark.

## Input

The runner sets `AOC_INPUT` to the chosen input file (`input.txt`, or `input_test.txt` with `-t`).
Part files read it through the helpers in `lib/aoc.rb`:

```ruby
require_relative "../../lib/aoc"

lines = input_lines
```

## Helpers

Put shared helpers in `lib/aoc.rb` (or other files it requires). Every part file requires it.
