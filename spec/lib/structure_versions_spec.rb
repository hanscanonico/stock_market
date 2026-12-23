# frozen_string_literal: true

require "rails_helper"

# A dump made on a database that ran another branch's migration carries its columns into master.
RSpec.describe "db/structure.sql" do
  it "lists the versions of the migrations in the repository, and no others" do
    listed = Rails.root.join("db/structure.sql").read.scan(/^\('(\d{14})'\)/).flatten
    migrations = Rails.root.glob("db/migrate/*.rb").map { |file| file.basename.to_s[/\A\d{14}/] }

    expect(listed).to match_array(migrations)
  end
end
