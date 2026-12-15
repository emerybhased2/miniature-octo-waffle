#!/usr/bin/env ruby
# frozen_string_literal: true

# Lists every sound in a Scratch/TurboWarp project.json with its duration.
#
# Usage:
#   ruby list_btd5_audio.rb <assets_dir> [output.csv]
#
# Duration comes from the project's own sampleCount / rate fields.
# If those are missing it falls back to ffprobe when available.

require 'csv'
require 'json'
require 'open3'

assets = File.expand_path(ARGV[0] || abort('usage: list_btd5_audio.rb <assets_dir> [output.csv]'))
csv_out = File.expand_path(ARGV[1] || File.join(assets, '..', 'audio_list.csv'))
project = JSON.parse(File.read(File.join(assets, 'project.json')))

def probe(path)
  out, status = Open3.capture2('ffprobe', '-v', 'error', '-show_entries', 'format=duration',
                               '-of', 'default=nw=1:nk=1', path)
  status.success? ? out.to_f : nil
rescue Errno::ENOENT
  nil
end

rows = project['targets'].flat_map do |t|
  (t['sounds'] || []).map do |s|
    dur = s['sampleCount'] && s['rate'].to_f.positive? ? s['sampleCount'].to_f / s['rate'] : nil
    dur ||= probe(File.join(assets, s['md5ext']))
    { target: t['name'], name: s['name'], format: s['dataFormat'], file: s['md5ext'],
      size_kb: (File.size(File.join(assets, s['md5ext'])) / 1024.0).round(1), seconds: dur&.round(2) }
  end
end

CSV.open(csv_out, 'w') do |csv|
  csv << %w[target name format seconds size_kb file]
  rows.each { |r| csv << r.values_at(:target, :name, :format, :seconds, :size_kb, :file) }
end

total = rows.sum { |r| r[:seconds].to_f }
puts format('%-26s %-6s %9s %9s', 'name', 'type', 'seconds', 'size_kb')
rows.sort_by { |r| -r[:seconds].to_f }.first(15).each do |r|
  puts format('%-26s %-6s %9s %9s', r[:name][0, 26], r[:format], r[:seconds], r[:size_kb])
end
puts "..."
puts "#{rows.size} sounds, #{rows.count { |r| r[:format] == 'mp3' }} mp3 / #{rows.count { |r| r[:format] == 'wav' }} wav, " \
     "total #{(total / 60).round(1)} min (top 15 longest shown)"
puts "CSV: #{csv_out}"
