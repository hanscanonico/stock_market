# frozen_string_literal: true

require "timeout"

module Assets
  # Runs one of the Python data scripts as a subprocess with a hard timeout,
  # draining and capturing stderr so a failure carries the script's own error
  # message. Shared by both full and incremental asset syncs.
  #
  #   Assets::PythonScriptRunnerService.call(
  #     timeout: 120,
  #     command: [python_path, script_path, symbol, output_file]
  #   )
  class PythonScriptRunnerService
    include Callable

    # Raised when the subprocess exits non-zero or exceeds its timeout.
    class Error < StandardError; end

    def initialize(timeout:, command:)
      @timeout = timeout
      @command = command.map(&:to_s)
    end

    def call
      err_read, err_write = IO.pipe
      pid = Process.spawn(*@command, err: err_write)
      err_write.close

      # Drain stderr in a thread so a chatty script can't deadlock on a full pipe.
      stderr = +""
      reader = Thread.new { stderr << err_read.read }

      status = wait_for(pid, reader, err_read)

      return if status&.exitstatus&.zero?

      raise Error, failure_message(status, stderr)
    end

    private

    def wait_for(pid, reader, err_read)
      status = nil
      Timeout.timeout(@timeout) { _pid, status = Process.wait2(pid) }
      status
    rescue Timeout::Error
      terminate(pid)
      raise Error, "Timeout after #{@timeout}s running: #{display_command}"
    ensure
      reader.join
      err_read.close
    end

    def terminate(pid)
      Process.kill("TERM", pid)
      Process.wait(pid)
    rescue Errno::ESRCH, Errno::ECHILD
      # process already gone
    end

    def failure_message(status, stderr)
      message = "Process exited with code #{status&.exitstatus} running: #{display_command}"
      message += " — #{stderr.strip}" if stderr.strip.present?
      message
    end

    def display_command
      @command.join(" ")
    end
  end
end
