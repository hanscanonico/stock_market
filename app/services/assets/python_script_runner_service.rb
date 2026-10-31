# frozen_string_literal: true

require "timeout"

module Assets
  # stderr is drained while the script runs so a failure carries the script's own message.
  class PythonScriptRunnerService
    include Callable

    # Raised when the subprocess fails to start, exits non-zero (except NO_DATA_EXIT_CODE) or exceeds its timeout.
    class Error < StandardError; end
    # Deliberately not an Error: AssetSyncJob retries Error, and retrying can't conjure data for this symbol.
    class NoDataError < StandardError; end

    KILL_GRACE = 5
    NO_DATA_EXIT_CODE = 3 # keep in sync with asset_data.py
    # The reason comes last, and attempt rows keep only their first 1000 characters.
    STDERR_TAIL = 500

    def initialize(timeout:, command:)
      @timeout = timeout
      @command = command.map(&:to_s)
    end

    def call
      err_read, pid = spawn_process

      # Drain stderr in a thread so a chatty script can't deadlock on a full pipe.
      stderr = +""
      reader = Thread.new { stderr << err_read.read }

      status = wait_for(pid, reader, err_read)

      return if status&.exitstatus&.zero?

      raise NoDataError, no_data_message(status, stderr) if status&.exitstatus == NO_DATA_EXIT_CODE

      raise Error, failure_message(status, stderr)
    end

    private

    def spawn_process
      err_read, err_write = IO.pipe
      begin
        pid = Process.spawn(*@command, err: err_write)
      rescue SystemCallError => e
        err_read.close
        raise Error, "Failed to start: #{e.message}"
      ensure
        err_write.close
      end
      [err_read, pid]
    end

    def wait_for(pid, reader, err_read)
      status = nil
      Timeout.timeout(@timeout) { _pid, status = Process.wait2(pid) }
      status
    rescue Timeout::Error
      signal = terminate(pid)
      raise Error, "Timeout after #{@timeout}s (killed with SIG#{signal}) running: #{display_command}"
    ensure
      reader.join
      err_read.close
    end

    def terminate(pid)
      Process.kill("TERM", pid)
      return "TERM" if reaped_within_grace?(pid)

      kill_hard(pid)
    rescue Errno::ESRCH, Errno::ECHILD
      "TERM"
    end

    def kill_hard(pid)
      Process.kill("KILL", pid)
      Process.wait(pid)
      "KILL"
    rescue Errno::ESRCH, Errno::ECHILD
      "KILL"
    end

    def reaped_within_grace?(pid)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + KILL_GRACE
      until Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline
        return true if Process.waitpid(pid, Process::WNOHANG)

        sleep 0.1
      end
      false
    end

    # The script's reason is its last line; yfinance logs its own noise to stderr ahead of it.
    def no_data_message(status, stderr)
      stderr.strip.lines.last || failure_message(status, stderr)
    end

    def failure_message(status, stderr)
      message = "Process exited with code #{status&.exitstatus} running: #{display_command}"
      message += " — #{stderr.strip.last(STDERR_TAIL)}" if stderr.strip.present?
      message
    end

    def display_command
      @command.join(" ")
    end
  end
end
