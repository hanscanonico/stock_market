# frozen_string_literal: true

require "socket"

# One real socket instead of a stubbed Net::HTTP, so the assertions see what the other site would receive.
module OneRequestServer
  def answering_one_request(status, body: "")
    server = TCPServer.new("127.0.0.1", 0)
    request = {}
    thread = Thread.new { read_and_answer(server.accept, status, body, request) }

    yield "http://127.0.0.1:#{server.addr[1]}", request
    thread.join(5)
  ensure
    thread&.kill
    server&.close
  end

  def unreachable_url
    TCPServer.open("127.0.0.1", 0) { |server| "http://127.0.0.1:#{server.addr[1]}" }
  end

  private

  def read_and_answer(client, status, body, request)
    request[:line] = client.gets
    request[:headers] = client.each_line.take_while { |line| line != "\r\n" }
                              .to_h { |line| line.chomp.split(": ", 2) }.transform_keys(&:downcase)
    request[:body] = client.read(request[:headers].fetch("content-length").to_i)
    client.write("HTTP/1.1 #{status} Status\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
    client.close
  end
end

RSpec.configure { |config| config.include OneRequestServer }
