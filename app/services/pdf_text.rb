require "open3"

class PdfText
  def self.call(path)
    text, error, status = Open3.capture3("pdftotext", "-layout", path, "-")

    if status.success?
      text
    else
      raise Importers::UnrecognizedFile, error
    end
  end
end
