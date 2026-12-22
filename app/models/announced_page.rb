# frozen_string_literal: true

# A page of the sitemap that search engines have been told about.
class AnnouncedPage < ApplicationRecord
  validates :url, presence: true, uniqueness: true
end
