require "base64"
require "zlib"

# Portable simulator screenshots, embedded in the same versioned bundle as the exercise.
module ReviewCapture
  def self.valid?(uri)
    return false unless uri.is_a?(String)
    type, data = uri.split(",", 2)
    return false if data.blank?
    image = Base64.strict_decode64(data)
    case type
    when "data:image/png;base64" then valid_png?(image)
    when "data:image/jpeg;base64" then image.start_with?("\xff\xd8\xff".b) && image.end_with?("\xff\xd9".b)
    else false
    end
  rescue ArgumentError
    false
  end

  def self.valid_png?(image)
    return false unless image.start_with?("\x89PNG\r\n\x1a\n".b) && image.byteslice(8, 8) == "\x00\x00\x00\x0dIHDR".b
    offset = 8
    has_pixels = false
    while offset + 12 <= image.bytesize
      length = image.unpack1("N", offset: offset)
      finish = offset + length + 12
      return false if finish > image.bytesize
      chunk = image.byteslice(offset + 4, length + 4)
      return false unless Zlib.crc32(chunk) == image.unpack1("N", offset: finish - 4)
      type = chunk.byteslice(0, 4)
      has_pixels ||= type == "IDAT" && length.positive?
      return has_pixels && length.zero? && finish == image.bytesize if type == "IEND"
      offset = finish
    end
    false
  end
  private_class_method :valid_png?
end
