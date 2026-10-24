# frozen_string_literal: true

module UrlPathEncoding
  # RFC 3986 pchar: = stays literal (ERB::Util.url_encode would emit %3D); ^ and / are encoded.
  def encode_path_segment(str)
    str.gsub(/[^A-Za-z0-9\-._~!$&'()*+,;=@:]/) { |c| "%#{c.ord.to_s(16).upcase}" }
  end
  module_function :encode_path_segment
end
