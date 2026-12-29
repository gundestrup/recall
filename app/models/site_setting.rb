# frozen_string_literal: true

# Settings an admin changes while the site runs. There is one row, made at the first change.
# == Schema Information
# Schema version: 20261228140000
#
# Table name: site_settings
# Database name: primary
#
#  id            :integer          not null, primary key
#  allow_signups :boolean          default(TRUE), not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#
class SiteSetting < ApplicationRecord
  validates :allow_signups, inclusion: { in: [ true, false ] }

  def self.instance
    first || new
  end

  CACHE_KEY = "site_settings/allow_signups"

  after_commit { Rails.cache.delete(CACHE_KEY) }

  # Asked by every page a guest sees, so it is cached. A page such as "not found" must show even when the database
  # cannot be read.
  def self.allow_signups?
    Rails.cache.fetch(CACHE_KEY) { instance.allow_signups? }
  rescue ActiveRecord::StatementInvalid
    true
  end
end
