# frozen_string_literal: true

class GapFormatterTmp
  RSpec::Core::Formatters.register self, :start, :example_group_started, :example_group_finished, :example_started,
                                   :example_finished, :stop

  def initialize(out)
    @out = out
    @nest = 0
    @gaps = []
    @examples = []
  end

  def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def start(_)
    @t0 = now
    @last = now
    @last_file = "(start)"
  end

  def example_group_started(notification)
    if @nest.zero?
      @gaps << [now - @last, @last_file, notification.group.file_path]
      @gs = now
    end
    @nest += 1
  end

  def example_group_finished(notification)
    @nest -= 1
    return unless @nest.zero?

    @last = now
    @last_file = notification.group.file_path
  end

  def example_started(_) = (@es = now)

  def example_finished(notification)
    @examples << [now - @es, notification.example.location]
  end

  def stop(_)
    @out.puts "GAPS total=#{(now - @t0).round(1)} gap_sum=#{@gaps.sum(&:first).round(2)}"
    @gaps.max_by(5, &:first).each { |g| @out.puts "GAP #{g[0].round(2)} after #{g[1]} before #{g[2]}" }
    @out.puts "EXAMPLE_SUM #{@examples.sum(&:first).round(1)}"
    @examples.max_by(8, &:first).each { |e| @out.puts "SLOW #{e[0].round(2)} #{e[1]}" }
  end
end
