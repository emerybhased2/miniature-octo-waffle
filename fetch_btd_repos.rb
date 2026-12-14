#!/usr/bin/env ruby
# frozen_string_literal: true

# Fetches the full contents of the BTD5 and BTD6 decomp repos.
#
# Usage:
#   ruby fetch_btd_repos.rb [output_dir]
#
# Each repo is cloned (full history, all files) into output_dir/<repo-name>.
# If a repo is already cloned, it is updated with `git pull` instead.
# If `git` is not installed, falls back to downloading the default-branch zip.

require 'fileutils'
require 'net/http'
require 'uri'

REPOS = {
  'BTD5-Decomp' => 'https://github.com/NKHook/BTD5-Decomp',
  'O3BTD6'      => 'https://github.com/Jakilip/O3BTD6'
}.freeze

def git_available?
  system('git', '--version', out: File::NULL, err: File::NULL)
end

def clone_or_update(name, url, dest)
  if Dir.exist?(File.join(dest, '.git'))
    puts "[#{name}] already cloned, updating..."
    system('git', '-C', dest, 'pull', '--ff-only') || abort("[#{name}] git pull failed")
  else
    puts "[#{name}] cloning #{url} -> #{dest}"
    system('git', 'clone', url, dest) || abort("[#{name}] git clone failed")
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

def download_zip(name, url, dest)
  require 'tmpdir'
  zip_path = File.join(Dir.tmpdir, "#{name}.zip")
  # /archive/HEAD.zip resolves to the repo's default branch
  puts "[#{name}] git not found, downloading zip archive..."
  File.binwrite(zip_path, http_get(URI("#{url}/archive/HEAD.zip")))
  FileUtils.mkdir_p(dest)
  system('unzip', '-q', '-o', zip_path, '-d', dest) || abort("[#{name}] unzip failed")
  File.delete(zip_path)
end

out_dir = File.expand_path(ARGV[0] || 'btd_repos')
FileUtils.mkdir_p(out_dir)
use_git = git_available?

REPOS.each do |name, url|
  dest = File.join(out_dir, name)
  begin
    use_git ? clone_or_update(name, url, dest) : download_zip(name, url, dest)
    puts "[#{name}] done"
  rescue StandardError => e
    warn "[#{name}] failed: #{e.message}"
  end
end

puts "\nAll repos saved under #{out_dir}"
