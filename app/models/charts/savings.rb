# frozen_string_literal: true

module Charts
  # What was paid in little by little and what it became. From zero and on a plain scale, unlike a sum that grows: the
  # room between the two lines is the gain.
  class Savings < Growth
    MOST_STEPS = 4

    def levels
      scale.round_values(scale.round_step(MOST_STEPS))
           .map { |value| Level.new(value: value, height: height_of(value)) }
    end

    private

    def height_of(amount) = scale.height_of(amount)
    def scale = @scale ||= Scale.new([0, *amounts], least: 0, height: SIZE)
  end
end
