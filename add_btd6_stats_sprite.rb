#!/usr/bin/env ruby
# frozen_string_literal: true

# Adds a "BTD6 Stats" sprite to a Scratch/TurboWarp project.json that already
# has the "BTD6 Towers" list (see integrate_btd6_into_project.rb).
#
# In the game: press the B key, type part of a BTD6 tower id such as
# "DartMonkey-205" and the sprite says that tower's stats row
# (id|cost|range|tier path1,path2,path3) for 6 seconds. The first match wins;
# the search runs in a "run without screen refresh" custom block, so it is instant.
#
# Usage:
#   ruby add_btd6_stats_sprite.rb <project.json>
#
# Re-running replaces the sprite instead of adding a second one.

require 'json'

path = ARGV[0] || abort('usage: add_btd6_stats_sprite.rb <project.json>')
project = JSON.parse(File.read(path))
stage = project['targets'].find { |t| t['isStage'] }
list_id, = stage['lists'].find { |_, (name, _)| name == 'BTD6 Towers' }
abort 'No "BTD6 Towers" list found; run integrate_btd6_into_project.rb first' unless list_id

SPRITE = 'BTD6 Stats'
project['targets'].delete_if { |t| t['name'] == SPRITE }

var_i = 'btd6s_var_i'
var_res = 'btd6s_var_result'
arg_id = 'btd6s_arg_name'
list = ['BTD6 Towers', list_id]
proccode = 'find btd6 tower %s'
mutation = lambda do |extra = {}|
  { 'tagName' => 'mutation', 'children' => [], 'proccode' => proccode,
    'argumentids' => JSON.generate([arg_id]), 'warp' => 'true' }.merge(extra)
end

item_of_i = lambda do |parent|
  { 'opcode' => 'data_itemoflist', 'next' => nil, 'parent' => parent,
    'inputs' => { 'INDEX' => [3, [12, 'i', var_i], [7, '1']] },
    'fields' => { 'LIST' => list }, 'shadow' => false, 'topLevel' => false }
end

b = {}
# --- main script -----------------------------------------------------------
b['hat'] = { 'opcode' => 'event_whenkeypressed', 'next' => 'show', 'parent' => nil, 'inputs' => {},
             'fields' => { 'KEY_OPTION' => ['b', nil] }, 'shadow' => false, 'topLevel' => true, 'x' => 20, 'y' => 20 }
b['show'] = { 'opcode' => 'looks_show', 'next' => 'ask', 'parent' => 'hat', 'inputs' => {}, 'fields' => {},
              'shadow' => false, 'topLevel' => false }
b['ask'] = { 'opcode' => 'sensing_askandwait', 'next' => 'call', 'parent' => 'show',
             'inputs' => { 'QUESTION' => [1, [10, 'BTD6 tower id? (e.g. DartMonkey-205)']] },
             'fields' => {}, 'shadow' => false, 'topLevel' => false }
b['call'] = { 'opcode' => 'procedures_call', 'next' => 'say', 'parent' => 'ask',
              'inputs' => { arg_id => [3, 'answer', [10, '']] }, 'fields' => {}, 'shadow' => false,
              'topLevel' => false, 'mutation' => mutation.call }
b['answer'] = { 'opcode' => 'sensing_answer', 'next' => nil, 'parent' => 'call', 'inputs' => {}, 'fields' => {},
                'shadow' => false, 'topLevel' => false }
b['say'] = { 'opcode' => 'looks_sayforsecs', 'next' => 'hide', 'parent' => 'call',
             'inputs' => { 'MESSAGE' => [3, [12, 'result', var_res], [10, 'Hello!']], 'SECS' => [1, [4, '6']] },
             'fields' => {}, 'shadow' => false, 'topLevel' => false }
b['hide'] = { 'opcode' => 'looks_hide', 'next' => nil, 'parent' => 'say', 'inputs' => {}, 'fields' => {},
              'shadow' => false, 'topLevel' => false }

# --- custom block definition (run without screen refresh) ------------------
b['def'] = { 'opcode' => 'procedures_definition', 'next' => 'set_i', 'parent' => nil,
             'inputs' => { 'custom_block' => [1, 'proto'] }, 'fields' => {}, 'shadow' => false,
             'topLevel' => true, 'x' => 20, 'y' => 400 }
b['proto'] = { 'opcode' => 'procedures_prototype', 'next' => nil, 'parent' => 'def',
               'inputs' => { arg_id => [1, 'argrep'] }, 'fields' => {}, 'shadow' => true, 'topLevel' => false,
               'mutation' => mutation.call('argumentnames' => '["name"]', 'argumentdefaults' => '[""]') }
b['argrep'] = { 'opcode' => 'argument_reporter_string_number', 'next' => nil, 'parent' => 'proto', 'inputs' => {},
                'fields' => { 'VALUE' => %w[name] + [nil] }, 'shadow' => true, 'topLevel' => false }
b['set_i'] = { 'opcode' => 'data_setvariableto', 'next' => 'set_res', 'parent' => 'def',
               'inputs' => { 'VALUE' => [1, [10, '0']] }, 'fields' => { 'VARIABLE' => ['i', var_i] },
               'shadow' => false, 'topLevel' => false }
b['set_res'] = { 'opcode' => 'data_setvariableto', 'next' => 'rep', 'parent' => 'set_i',
                 'inputs' => { 'VALUE' => [1, [10, 'No match']] }, 'fields' => { 'VARIABLE' => ['result', var_res] },
                 'shadow' => false, 'topLevel' => false }
b['rep'] = { 'opcode' => 'control_repeat', 'next' => nil, 'parent' => 'set_res',
             'inputs' => { 'TIMES' => [3, 'len', [6, '10']], 'SUBSTACK' => [2, 'chg'] }, 'fields' => {},
             'shadow' => false, 'topLevel' => false }
b['len'] = { 'opcode' => 'data_lengthoflist', 'next' => nil, 'parent' => 'rep', 'inputs' => {},
             'fields' => { 'LIST' => list }, 'shadow' => false, 'topLevel' => false }
b['chg'] = { 'opcode' => 'data_changevariableby', 'next' => 'if', 'parent' => 'rep',
             'inputs' => { 'VALUE' => [1, [4, '1']] }, 'fields' => { 'VARIABLE' => ['i', var_i] },
             'shadow' => false, 'topLevel' => false }
b['if'] = { 'opcode' => 'control_if', 'next' => nil, 'parent' => 'chg',
            'inputs' => { 'CONDITION' => [2, 'and'], 'SUBSTACK' => [2, 'set_hit'] }, 'fields' => {},
            'shadow' => false, 'topLevel' => false }
b['and'] = { 'opcode' => 'operator_and', 'next' => nil, 'parent' => 'if',
             'inputs' => { 'OPERAND1' => [2, 'eq'], 'OPERAND2' => [2, 'contains'] }, 'fields' => {},
             'shadow' => false, 'topLevel' => false }
b['eq'] = { 'opcode' => 'operator_equals', 'next' => nil, 'parent' => 'and',
            'inputs' => { 'OPERAND1' => [3, [12, 'result', var_res], [10, '']], 'OPERAND2' => [1, [10, 'No match']] },
            'fields' => {}, 'shadow' => false, 'topLevel' => false }
b['contains'] = { 'opcode' => 'operator_contains', 'next' => nil, 'parent' => 'and',
                  'inputs' => { 'STRING1' => [3, 'item1', [10, '']], 'STRING2' => [3, 'argval', [10, '']] },
                  'fields' => {}, 'shadow' => false, 'topLevel' => false }
b['item1'] = item_of_i.call('contains')
b['argval'] = { 'opcode' => 'argument_reporter_string_number', 'next' => nil, 'parent' => 'contains', 'inputs' => {},
                'fields' => { 'VALUE' => ['name', nil] }, 'shadow' => false, 'topLevel' => false }
b['set_hit'] = { 'opcode' => 'data_setvariableto', 'next' => nil, 'parent' => 'if',
                 'inputs' => { 'VALUE' => [3, 'item2', [10, '']] }, 'fields' => { 'VARIABLE' => ['result', var_res] },
                 'shadow' => false, 'topLevel' => false }
b['item2'] = item_of_i.call('set_hit')

costume = project['targets'].flat_map { |t| t['costumes'] || [] }.find { |c| c['name'] == 'Thumbnail' } ||
          project['targets'].flat_map { |t| t['costumes'] || [] }.first

project['targets'] << {
  'isStage' => false, 'name' => SPRITE,
  'variables' => { var_i => ['i', 0], var_res => ['result', ''] },
  'lists' => {}, 'broadcasts' => {}, 'blocks' => b, 'comments' => {},
  'currentCostume' => 0, 'costumes' => [costume.dup], 'sounds' => [], 'volume' => 100,
  'layerOrder' => project['targets'].map { |t| t['layerOrder'].to_i }.max + 1,
  'visible' => false, 'x' => 0, 'y' => 0, 'size' => 8, 'direction' => 90,
  'draggable' => false, 'rotationStyle' => 'all around'
}

File.write(path, JSON.generate(project))
puts "Added sprite \"#{SPRITE}\" (press B in the game) to #{path}"
