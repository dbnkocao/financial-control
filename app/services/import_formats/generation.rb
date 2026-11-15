class ImportFormats::Generation
  def self.available? = Rails.configuration.x.import_format_ai.model.present?
end
