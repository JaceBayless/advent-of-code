require_relative "../../lib/aoc"

lines = input_lines

p lines.map(&:to_i).tally.sort_by { |_k, v| -v }.to_h.keys.first(3).inject(&:*)