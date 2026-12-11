#!/usr/bin/env ruby
# Advent of Code runner. See README.md for usage.

require "fileutils"
require "net/http"
require "optparse"

ROOT = __dir__
LIB_DIR = File.join(ROOT, "lib")
USER_AGENT = "github.com/jace advent-of-code runner (ruby)"

# The runner sets AOC_INPUT (input.txt, or input_test.txt with -t).
TEMPLATE = <<~RUBY
  require_relative "../../lib/aoc"

  lines = input_lines
RUBY

module Runner
  module_function

  # ---- Locating solutions -------------------------------------------------

  def day_dir(year, day)
    File.join(ROOT, year.to_s, format("day_%02d", day.to_i))
  end

  def latest_day_dir
    Dir[File.join(ROOT, "[0-9][0-9][0-9][0-9]", "day_[0-9][0-9]")].max ||
      abort("No day directories yet. Try: ruby run.rb new")
  end

  def part_file(dir, part = nil)
    if part
      file = File.join(dir, "part_#{part}.rb")
      return file if File.exist?(file)

      abort("#{file.delete_prefix("#{ROOT}/")} doesn't exist yet (press b in watch mode to copy part a)")
    end

    # Prefer part b once it's been touched beyond the template.
    %w[b a].map { |p| File.join(dir, "part_#{p}.rb") }
      .find { |f| File.exist?(f) && (f.end_with?("part_a.rb") || File.read(f) != TEMPLATE) } ||
      abort("No part files in #{dir}")
  end

  # Accepts: nothing (latest), a file path, a day dir, or YEAR DAY [PART].
  def resolve_target(args)
    if args.empty?
      part_file(latest_day_dir)
    elsif File.file?(args[0])
      File.expand_path(args[0])
    elsif args[0] =~ /\A\d{4}\z/ && args[1] =~ /\A\d{1,2}\z/
      part_file(day_dir(args[0], args[1]), args[2])
    elsif File.directory?(args[0])
      part_file(File.expand_path(args[0]), args[1])
    elsif args[0] =~ /\A[ab]\z/
      part_file(latest_day_dir, args[0])
    else
      abort("Don't know how to run #{args.join(" ")}. See: ruby run.rb --help")
    end
  end

  # ---- Running -------------------------------------------------------------

  # Runs the solution in a forked process so every run starts with a clean
  # slate (no leftover classes/constants from the previous run) and a crash
  # can't take down the watcher.
  def execute(file, test:)
    dir = File.dirname(file)
    input = File.join(dir, test ? "input_test.txt" : "input.txt")

    puts "\e[1m▶ #{file.delete_prefix("#{ROOT}/")}\e[0m  (#{File.basename(input)})"
    puts "  ⚠ #{File.basename(input)} is missing or empty" unless File.size?(input)

    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    pid = fork do
      Dir.chdir(dir)
      ENV["AOC_INPUT"] = input
      $PROGRAM_NAME = file
      ARGV.replace(test ? ["--test"] : [])
      load file
    end
    Process.wait(pid)
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
    success = $?.success?

    puts format("\e[%sm%s in %s\e[0m", success ? "32" : "31", success ? "✔ Done" : "✘ Failed", duration(elapsed))
    File.write("#{file}.benchmark", "Execution Time: #{elapsed.round(4)} seconds\n") if success && !test
    success
  end

  def duration(seconds)
    seconds < 1 ? "#{(seconds * 1000).round(1)}ms" : "#{seconds.round(3)}s"
  end

  def watch(file, test:)
    require "listen"

    lock = Mutex.new
    state = { file:, test: }
    rerun = lambda do |reason = nil|
      lock.synchronize do
        print "\e[H\e[2J" if $stdout.tty?
        puts reason if reason
        execute(state[:file], test: state[:test])
        puts "\e[2m[enter] rerun  [t] toggle test input  [a/b] switch part  [q] quit\e[0m" if $stdin.tty?
      end
    end

    listener = Listen.to(File.dirname(file), LIB_DIR, only: /\.(rb|txt)\z/) do |modified, added, _removed|
      changed = (modified + added).reject { |f| f.end_with?(".benchmark") }
      rerun.call("Changed: #{changed.map { |f| File.basename(f) }.join(", ")}") if changed.any?
    end
    listener.start
    rerun.call

    unless $stdin.tty?
      sleep
    end

    while (command = $stdin.gets)
      case command.strip
      when "q" then break
      when "t" then state[:test] = !state[:test]
      when "a", "b"
        target = File.join(File.dirname(state[:file]), "part_#{command.strip}.rb")
        FileUtils.cp(state[:file], target) unless File.exist?(target) # start part b from part a
        state[:file] = target
      end
      rerun.call
    end
  rescue Interrupt
    nil
  ensure
    listener&.stop
  end

  # ---- Scaffolding ---------------------------------------------------------

  def session_cookie
    ENV["AOC_SESSION"] || [File.join(ROOT, ".aoc_session"), File.expand_path("~/.config/aoc/session")]
      .find { |f| File.exist?(f) }&.then { |f| File.read(f).strip }
  end

  def http_get(path, cookie: nil)
    uri = URI("https://adventofcode.com#{path}")
    headers = { "User-Agent" => USER_AGENT }
    headers["Cookie"] = "session=#{cookie}" if cookie
    response = Net::HTTP.get_response(uri, headers)
    response.is_a?(Net::HTTPSuccess) ? response.body : nil
  end

  def fetch_input(year, day, dir)
    target = File.join(dir, "input.txt")
    return puts("  input.txt already present") if File.size?(target)

    cookie = session_cookie
    unless cookie
      puts "  ⚠ No session cookie (set AOC_SESSION or write ~/.config/aoc/session); input.txt left empty"
      return
    end

    body = http_get("/#{year}/day/#{day.to_i}/input", cookie:)
    if body
      File.write(target, body)
      puts "  ✔ Downloaded input.txt (#{body.lines.size} lines)"
    else
      puts "  ⚠ Couldn't download input (not unlocked yet or bad/expired cookie)"
    end
  end

  # Best guess at the example: the first <pre><code> block after "example".
  def fetch_example(year, day, dir)
    target = File.join(dir, "input_test.txt")
    return if File.size?(target)

    html = http_get("/#{year}/day/#{day.to_i}") or return
    after_example = html.split(/for example/i, 2).last
    code = after_example[%r{<pre><code>(.*?)</code></pre>}m, 1] or return
    example = code.gsub(/<[^>]+>/, "")
      .gsub("&lt;", "<").gsub("&gt;", ">").gsub("&quot;", '"').gsub("&#39;", "'").gsub("&amp;", "&")
    File.write(target, example)
    puts "  ✔ Guessed input_test.txt from the puzzle example — double check it"
  end

  def scaffold(year, day)
    dir = day_dir(year, day)
    FileUtils.mkdir_p(dir)
    puts "#{dir.delete_prefix("#{ROOT}/")}  (https://adventofcode.com/#{year}/day/#{day.to_i})"

    %w[a b].each do |part|
      file = File.join(dir, "part_#{part}.rb")
      File.write(file, TEMPLATE) unless File.exist?(file)
    end
    %w[input.txt input_test.txt].each { |f| FileUtils.touch(File.join(dir, f)) }

    fetch_example(year, day, dir)
    fetch_input(year, day, dir)
  end

  # ---- Listing -------------------------------------------------------------

  def solved?(file)
    File.exist?("#{file}.benchmark") || (File.exist?(file) && File.read(file) != TEMPLATE)
  end

  def benchmark(file)
    seconds = File.exist?("#{file}.benchmark") && File.read("#{file}.benchmark")[/[\d.]+(?= seconds)/]
    seconds ? duration(seconds.to_f) : "-"
  end

  def list
    days = Dir[File.join(ROOT, "[0-9][0-9][0-9][0-9]", "day_[0-9][0-9]")].sort
    days.group_by { |dir| File.basename(File.dirname(dir)) }.each do |year, dirs|
      solved = dirs.select { |dir| %w[a b].any? { |p| solved?(File.join(dir, "part_#{p}.rb")) } }
      next if solved.empty?

      puts "\e[1m#{year}\e[0m"
      solved.each do |dir|
        times = %w[a b].map { |p| format("%s: %-8s", p, benchmark(File.join(dir, "part_#{p}.rb"))) }
        puts "  Day #{dir[/\d+\z/]}  #{times.join("  ")}".rstrip
      end
    end
  end
end

# ---- CLI -------------------------------------------------------------------

options = { test: false, watch: true }
parser = OptionParser.new do |opts|
  opts.banner = <<~USAGE
    Usage:
      ruby run.rb [TARGET] [options]     Run a solution (watches for changes by default)
      ruby run.rb new [YEAR] [DAY]       Scaffold a day (defaults to today) and fetch input
      ruby run.rb fetch [YEAR] [DAY]     Download input for an existing day
      ruby run.rb list                   List solved days with saved benchmark times

    TARGET is one of:
      (nothing)          latest day, latest part
      a | b              that part of the latest day
      YEAR DAY [a|b]     e.g. 2026 1 b
      path/to/part_a.rb  or a day directory

    Options:
  USAGE
  opts.on("-t", "--test", "Use input_test.txt") { options[:test] = true }
  opts.on("-o", "--once", "Run once instead of watching") { options[:watch] = false }
  opts.on("-h", "--help") { puts opts; exit }
end
args = parser.parse(ARGV)

case args.first
when "new", "fetch"
  today = Time.now.getlocal("-05:00") # puzzles unlock at midnight EST
  year = args[1] || today.year
  day = args[2] || today.day
  if args.first == "new"
    Runner.scaffold(year, day)
  else
    Runner.fetch_input(year, day, Runner.day_dir(year, day))
  end
when "list"
  Runner.list
else
  file = Runner.resolve_target(args)
  if options[:watch]
    Runner.watch(file, test: options[:test])
  else
    exit Runner.execute(file, test: options[:test])
  end
end
