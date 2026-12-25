# frozen_string_literal: true

namespace :stylesheets do
  desc "Join the stylesheets, in the order they load in, in the single file that production serves"
  task join: :environment do
    joined = Rails.root.join("tmp/stylesheets/site.css")
    joined.dirname.mkpath
    joined.write(Rails.root.glob("app/assets/stylesheets/*.css").sort.map(&:read).join("\n"))
  end
end

Rake::Task["assets:precompile"].enhance(["stylesheets:join"])
