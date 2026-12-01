class Machine
  class Button
    attr_reader :toggles

    def initialize(toggles)
      @toggles = toggles
    end
  end

  attr_reader :indicator_lights, :buttons

  def initialize(line)
    split_line = line.split(" ")
    @buttons = split_line[1..-2].map do |button|
      Button.new(button.gsub(/\(|\)/, "").split(",").map(&:to_i))
    end
    @joltage_levels = split_line[-1].gsub(/\{|\}/, "").split(",").map(&:to_i)
  end

  def fewest_press_required
    presses = @joltage_levels.max

    loop do
      puts "checking #{presses}"
      combinations = combinations(presses)
      if combinations.any?
        return presses
      end

      presses += 1
    end
  end

  def combinations(depth, current_index = 0, current_combination = [], running_joltage_levels = @joltage_levels)
    if depth == 0
      if running_joltage_levels.all?(0)
        return [current_combination]
      else
        return []
      end
    end

    # [1, 2, 3, 4] => 1 * 10^0 + 2 * 10^1 + 3 * 10^2 + 4 * 10^3 = 4321

    valid_combinations = []
    @buttons[current_index..].each_with_index do |button, index|
      new_depth = depth - 1
      new_index = current_index + index
      new_current_combination = current_combination.append(button)
      new_joltage_levels = running_joltage_levels.dup
      button.toggles.each do |toggle|
        new_joltage_levels[toggle] -= 1
      end

      next if new_joltage_levels.any? { _1 > depth }

      valid_combinations.concat(combinations(new_depth, new_index, new_current_combination, new_joltage_levels))
      break if valid_combinations.any?
    end

    valid_combinations
  end
end

machines = File.read("input_test.txt").split("\n").map do |line|
  Machine.new(line)
end

sum = 0
machines.each_with_index do |m, index|
  puts "machine #{index + 1} of #{machines.length}"
  sum += m.fewest_press_required
end
