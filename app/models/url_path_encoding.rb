# frozen_string_literal: true

module UrlPathEncoding
  # Percent-encode only characters unsafe in URL path segments (RFC 3986 pchar).
  # = is a sub-delimiter and is intentionally left literal (unlike ERB::Util.url_encode
  # which encodes it as %3D); ^ and / are encoded since they are not valid pchar chars.
  def encode_path_segment(str)
    str.gsub(/[^A-Za-z0-9\-._~!$&'()*+,;=@:]/) { |c| "%#{c.ord.to_s(16).upcase}" }
  end
  module_function :encode_path_segment
end
