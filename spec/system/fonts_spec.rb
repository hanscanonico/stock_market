# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Fonts", :js do
  faces = ["400 16px Inter", "700 16px Inter", "400 16px 'IBM Plex Mono'", "500 16px 'IBM Plex Mono'",
           "600 16px 'IBM Plex Mono'", "600 16px Newsreader", "italic 400 16px Newsreader"]

  before do
    driven_by(:selenium_chrome_headless)
    visit root_path
  end

  def loaded_faces(font, text)
    page.evaluate_async_script(<<~JS, font, text)
      const [font, text, done] = arguments;
      document.fonts.load(font, text).then((faces) => done(faces.length), () => done("failed"));
    JS
  end

  [*faces.product(%w[Aé Łő]), ["400 16px Inter", "Σ"]].each do |font, text|
    it "serves #{font} for #{text}" do
      expect(loaded_faces(font, text)).to eq(1)
    end
  end

  it "asks nothing of Google before the visitor answers the cookie banner" do
    hosts = page.evaluate_script("performance.getEntriesByType('resource').map((entry) => new URL(entry.name).hostname)")

    expect(hosts.grep(/google|gstatic/)).to be_empty
  end
end
