# Prints one value from .env.local, for .kamal/secrets. Kamal expands "$name" in
# what this prints, so "$" is escaped; otherwise part of a password would vanish.
require "dotenv"

print Dotenv.parse(".env.local")[ARGV.first].to_s.gsub(/\$(?!\()/) { "\\$" }
