#!/usr/bin/env ruby
# frozen_string_literal: true

# Embeds a trimmed subset of the BTD6 game data into a Scratch/TurboWarp
# project.json (e.g. the extracted BTD5 demo) as Stage lists named "BTD6 ...".
#
# Usage:
#   ruby integrate_btd6_into_project.rb <btd6_all.json> <project.json>
#
# Lists added (one item per row, fields separated by "|"):
#   BTD6 Towers     id|cost|range|tier path1,path2,path3
#   BTD6 Upgrades   name|cost|path|tier        (paragons excluded)
#   BTD6 Bloons     id|maxHealth|speed|leakDamage|camo|grow|moab
#   BTD6 Rounds     round|Bloon xCount, Bloon xCount ...   (DefaultRoundSet)
#
# The original project.json is saved once as project.json.bak. Re-running is
# safe: previously added "BTD6 ..." lists are replaced, not duplicated.

require 'fileutils'
require 'json'

data_path, project_path = ARGV
abort 'usage: integrate_btd6_into_project.rb <btd6_all.json> <project.json>' unless data_path && project_path

data    = JSON.parse(File.read(data_path))
project = JSON.parse(File.read(project_path))

backup = "#{project_path}.bak"
FileUtils.cp(project_path, backup) unless File.exist?(backup)

num = ->(v) { v.is_a?(Float) && v == v.to_i ? v.to_i : v }

towers = data['Towers'].flat_map do |_, variants|
  variants.map do |id, t|
    next unless t.is_a?(Hash) && t.key?('cost')

    tiers = Array(t['tiers']).join(',')
    "#{id}|#{num.(t['cost'])}|#{num.(t['range'])}|#{t['tier']} #{tiers}"
  end
end.compact

upgrades = data['Upgrades'].map do |name, u|
  next if u['IsParagon']

  "#{name}|#{num.(u['cost'])}|#{u['path']}|#{u['tier']}"
end.compact

bloons = data['Bloons'].map do |id, outer|
  b = outer.is_a?(Hash) && outer[id].is_a?(Hash) ? outer[id] : outer
  next unless b.is_a?(Hash) && b.key?('maxHealth')

  [id, num.(b['maxHealth']), num.(b['speed']), num.(b['leakDamage']),
   b['isCamo'], b['isGrow'], b['isMoab']].join('|')
end.compact

rounds = data.dig('Rounds', 'DefaultRoundSet').to_h.sort_by { |k, _| k.to_i }.map do |n, r|
  groups = Array(r['groups']).map { |g| "#{g['bloon']} x#{g['count']}" }.join(', ')
  "#{n}|#{groups}"
end

new_lists = {
  'BTD6 Towers' => towers,
  'BTD6 Upgrades' => upgrades,
  'BTD6 Bloons' => bloons,
  'BTD6 Rounds' => rounds
}

stage = project['targets'].find { |t| t['isStage'] } || project['targets'].first
stage['lists'].delete_if { |_, (name, _)| name.start_with?('BTD6 ') }
new_lists.each_with_index do |(name, items), i|
  stage['lists']["btd6_list_#{i}"] = [name, items]
end

File.write(project_path, JSON.generate(project))
new_lists.each { |name, items| puts format('%-14s %5d rows', name, items.size) }
puts "Updated #{project_path} (backup: #{backup})"
