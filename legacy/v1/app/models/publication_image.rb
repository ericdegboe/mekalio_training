class PublicationImage < ApplicationRecord
  belongs_to :publication

  def self.mime_type(bytes)
    case bytes
    when /\A\xFF\xD8\xFF/n then "image/jpeg"
    when /\A\x89PNG\r\n\x1A\n/n then "image/png"
    when /\ARIFF.{4}WEBPVP8/mn then "image/webp"
    end
  end
end
