#!/usr/bin/env ruby
# frozen_string_literal: true

# Fetches the Btd6ModHelper/btd6-game-data repo (exported BTD6 game data:
# towers, bloons, upgrades, maps, rounds, etc. as ~10k JSON files, ~200 MB).
#
# Usage:
#   ruby fetch_btd6_game_data.rb [output_dir] [--full]
#
# By default it makes a shallow clone (latest commit only) which is much
# smaller and faster. Pass --full to get the complete git history.
# If the repo is already cloned in output_dir, it is updated instead.
# If `git` is not installed, falls back to downloading the zip archive.

require 'fileutils'
require 'net/http'
require 'tmpdir'
require 'uri'

NAME = 'btd6-game-data'
URL  = 'https://github.com/Btd6ModHelper/btd6-game-data'

def git_available?
  system('git', '--version', out: File::NULL, err: File::NULL)
end

def clone_or_update(dest, full)
  if Dir.exist?(File.join(dest, '.git'))
    puts "Already cloned, updating #{dest}..."
    args = full ? [] : ['--depth', '1']
    system('git', '-C', dest, 'fetch', *args, 'origin') || abort('git fetch failed')
    system('git', '-C', dest, 'reset', '--hard', 'FETCH_HEAD', out: File::NULL) || abort('git reset failed')
  else
    puts "Cloning #{URL} -> #{dest} (#{full ? 'full history' : 'shallow'})"
    args = full ? [] : ['--depth', '1']
    # GIT_LFS_SKIP_SMUDGE avoids aborting if the repo ever uses LFS
    env = { 'GIT_LFS_SKIP_SMUDGE' => '1' }
    system(env, 'git', 'clone', *args, URL, dest) || abort('git clone failed')
  end
end

def http_get(uri, limit = 10)
  raise 'too many redirects' if limit.zero?

  Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https') do |http|
    res = http.get(uri.request_uri)
    case res
    when Net::HTTPSuccess then res.body
    when Net::HTTPRedirection then http_get(URI(res['location']), limit - 1)
    else raise "HTTP #{res.code} for #{uri}"
    end
  end
end

def download_zip(dest)
  puts 'git not found, downloading zip archive...'
  zip_path = File.join(Dir.tmpdir, "#{NAME}.zip")
  File.binwrite(zip_path, http_get(URI("#{URL}/archive/HEAD.zip")))
  FileUtils.mkdir_p(dest)
  system('unzip', '-q', '-o', zip_path, '-d', dest) || abort('unzip failed')
  File.delete(zip_path)
end

full = ARGV.delete('--full')
out_dir = File.expand_path(ARGV[0] || 'btd6_game_data')
FileUtils.mkdir_p(out_dir)
dest = File.join(out_dir, NAME)

git_available? ? clone_or_update(dest, full) : download_zip(dest)

json_count = Dir.glob(File.join(dest, '**', '*.json')).size
puts "\nDone: #{json_count} JSON files saved under #{dest}"
