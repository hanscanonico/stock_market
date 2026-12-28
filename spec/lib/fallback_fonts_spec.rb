# frozen_string_literal: true

require "rails_helper"

# While our fonts load, others stand in for them. Of another size, they make the lines wrap anew once ours arrive.
RSpec.describe "Fonts shown until ours arrive" do
  let(:faces) do
    css = Rails.root.join("app/assets/stylesheets/fonts.css").read
    css.scan(/@font-face \{(.*?)\}/m).flatten.map { |face| face.scan(/([\w-]+):\s*([^;]+);/).to_h }
  end
  let(:stacks) { Rails.root.join("app/assets/stylesheets/00-tokens-brand.css").read.scan(/--font-(?:display|sans):\s*([^;]+);/).flatten }

  def weights_by_style(faces)
    faces.group_by { |face| face.fetch("font-style", "normal") }
         .transform_values { |same| same.flat_map { |face| face["font-weight"].split.map(&:to_i) }.minmax }
  end

  # The heights of our fonts, in hundredths of their size.
  { "Inter" => [96.9, 24.1], "Newsreader" => [73.5, 26.5] }.each do |font, heights|
    context "with #{font}" do
      let(:stand_ins) { faces.select { |face| face["font-family"].start_with?(%("#{font} )) } }

      it "takes the same height" do
        sizes = stand_ins.map do |face|
          face.values_at("ascent-override", "descent-override").map { |share| share.to_f * face["size-adjust"].to_f / 100 }
        end

        expect(sizes).to be_present.and all(match([be_within(0.1).of(heights.first), be_within(0.1).of(heights.last)]))
      end

      it "comes right after it, before any font that isn't adjusted" do
        names = stacks.find { |stack| stack.start_with?("'#{font}'") }.split(", ").map { |name| name.delete("'") }

        expect(names.drop(1).take_while { |name| name.start_with?(font) })
          .to match_array(stand_ins.map { |face| face["font-family"].delete('"') }.uniq)
      end

      it "draws nothing that ours lacks, as it would stay on the page", :aggregate_failures do
        ours = faces.find { |face| face["src"].include?("#{font.downcase}-latin.woff2") }

        expect(ours["unicode-range"]).to include("U+0000-00FF")
        expect(stand_ins.pluck("unicode-range")).to all(eq(ours["unicode-range"]))
      end

      it "covers every weight of ours, in each of its styles" do
        ours = weights_by_style(faces.select { |face| face["font-family"] == %("#{font}") })

        expect(stand_ins.group_by { |face| face["font-family"] }.values.map { |same| weights_by_style(same) }).to all(eq(ours))
      end
    end
  end
end
