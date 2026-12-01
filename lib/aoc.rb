# Shared helpers. Every part file requires this, and the runner reruns when it changes.
# The runner sets AOC_INPUT (input.txt, or input_test.txt with -t).

# Whole input as a string, trailing newline stripped.
def input
  File.read(ENV.fetch("AOC_INPUT", "input.txt")).chomp
end

# Input split into lines, without newlines.
def input_lines
  input.lines(chomp: true)
end