#!/usr/bin/env ruby

if ARGV.length != 2
  abort 'usage: ruby main.rb input.txt report.txt'
end

input_path, report_path = ARGV
positions = Hash.new { |hash, line| hash[line] = [] }
line_count = 0

begin
  File.foreach(input_path, encoding: 'UTF-8').with_index(1) do |line, index|
    abort "invalid UTF-8 on line #{index}" unless line.valid_encoding?

    positions[line.chomp] << index
    line_count = index
  end

  duplicate_lines = positions.select { |_line, numbers| numbers.length > 1 }
  duplicate_occurrences = duplicate_lines.values.sum { |numbers| numbers.length - 1 }
  summary = [
    "lines: #{line_count}",
    "distinct lines: #{positions.length}",
    "repeated lines: #{duplicate_lines.length}",
    "extra occurrences: #{duplicate_occurrences}"
  ]

  File.open(report_path, 'w:UTF-8') do |report|
    report.puts(summary, '')
    duplicate_lines.each do |line, numbers|
      report.puts "#{line.inspect}\tcount=#{numbers.length}\tlines=#{numbers.join(',')}"
    end
  end
  puts summary
rescue SystemCallError => error
  abort error.message
end
