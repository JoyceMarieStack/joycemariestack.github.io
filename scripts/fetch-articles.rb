#!/usr/bin/env ruby
# frozen_string_literal: true

# Fetches the Joyce Stack newsletter's article list from Commune and writes
# _data/work_articles.json for the /blog/ page.
#
# Source: https://work.joycestack.com/archive.md
# Commune publishes no RSS/Atom feed (/feed is an HTML page; /rss, /feed.xml
# etc. 404) and its JSON API needs a key. The archive is published as
# Markdown, one article per line:
#
#   - 2026-07-14 - [Title](https://work.joycestack.com/a/slug) - optional summary
#
# On any failure (network, HTTP status, zero parsed items) this prints a
# warning, exits 0 and leaves the existing JSON untouched, so builds never break.
#
# Stdlib only: net/http, uri, json.

require "net/http"
require "uri"
require "json"

SOURCE_URL = "https://work.joycestack.com/archive.md"
OUTPUT = File.expand_path("../_data/work_articles.json", __dir__)
MAX_REDIRECTS = 3
LINE_RE = /\A- (\d{4}-\d{2}-\d{2}) - \[(.+?)\]\((https?:\/\/[^)\s]+)\)(?: - (.+))?\z/

def warn_and_exit(message)
  warn "fetch-articles: WARNING: #{message}. Keeping existing #{File.basename(OUTPUT)}."
  exit 0
end

def fetch(url, redirects_left = MAX_REDIRECTS)
  uri = URI(url)
  response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                             open_timeout: 10, read_timeout: 20) do |http|
    request = Net::HTTP::Get.new(uri)
    request["User-Agent"] = "site-build-fetch-articles/1.0"
    request["Accept"] = "text/markdown, text/plain"
    http.request(request)
  end

  case response
  when Net::HTTPSuccess
    response.body.to_s.force_encoding("UTF-8")
  when Net::HTTPRedirection
    raise "too many redirects" if redirects_left.zero?

    fetch(URI.join(url, response["location"]).to_s, redirects_left - 1)
  else
    raise "HTTP #{response.code} from #{url}"
  end
end

begin
  body = fetch(SOURCE_URL)
rescue StandardError => e
  warn_and_exit("could not fetch #{SOURCE_URL} (#{e.class}: #{e.message})")
end

articles = body.each_line.filter_map do |line|
  m = LINE_RE.match(line.strip)
  next unless m

  item = { "title" => m[2], "url" => m[3], "date" => m[1] }
  item["summary"] = m[4].strip if m[4] && !m[4].strip.empty?
  item
end

warn_and_exit("parsed zero articles from #{SOURCE_URL}; format may have changed") if articles.empty?

if (total = body[/^articles_total:\s*(\d+)/, 1]&.to_i) && articles.size < total
  warn "fetch-articles: WARNING: parsed #{articles.size} of #{total} articles " \
       "(archive is paginated; only page 1 is fetched)."
end

# Newest first; same-day items keep their source order (sort_by isn't stable).
articles = articles.each_with_index.sort_by { |a, i| [a["date"], -i] }.reverse.map(&:first)

begin
  File.write(OUTPUT, JSON.pretty_generate(articles) + "\n")
rescue StandardError => e
  warn_and_exit("could not write #{OUTPUT} (#{e.message})")
end

puts "fetch-articles: wrote #{articles.size} articles to #{OUTPUT}"
