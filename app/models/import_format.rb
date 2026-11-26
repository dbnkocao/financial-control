class ImportFormat < ApplicationRecord
  CSV_ONLY_FIELDS = %i[csv_header date_column amount_column description_column identifier_column].freeze
  PDF_ONLY_FIELDS = %i[identification_text due_date_pattern section_pattern candidate_pattern line_pattern credit_marker_pattern printed_total_pattern total_excluded_prefix].freeze
  PATTERN_FIELDS = %i[due_date_pattern section_pattern candidate_pattern line_pattern credit_marker_pattern printed_total_pattern].freeze

  belongs_to :user
  has_many :accounts, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }

  enum :file_type, { csv: "csv", pdf: "pdf" }, validate: true
  enum :amount_format, { decimal_point: "decimal_point", decimal_comma: "decimal_comma" }, validate: true
  enum :sign, { as_is: "as_is", negate: "negate" }, validate: true

  scope :ordered, -> { order(Arel.sql("lower(name)")) }

  before_validation :blank_fields_for_other_file_type

  validate :required_fields_present
  validate :patterns_compile
  validate :line_pattern_has_required_groups
  validate :due_date_pattern_has_required_groups
  validate :due_date_pattern_required_when_line_lacks_year

  private
    def blank_fields_for_other_file_type
      if csv?
        PDF_ONLY_FIELDS.each { |field| self[field] = nil }
      elsif pdf?
        CSV_ONLY_FIELDS.each { |field| self[field] = nil }
      end
    end

    def required_fields_present
      if csv?
        require_fields(%i[csv_header date_column amount_column description_column date_format])
      elsif pdf?
        require_fields(%i[candidate_pattern line_pattern])
      end
    end

    def require_fields(fields)
      fields.each { |field| errors.add(field, :blank) if public_send(field).blank? }
    end

    def patterns_compile
      PATTERN_FIELDS.each do |field|
        value = public_send(field)
        next if value.blank?

        begin
          Regexp.new(value)
        rescue RegexpError => e
          errors.add(field, e.message)
        end
      end
    end

    def line_pattern_has_required_groups
      pattern = compiled_pattern(:line_pattern)
      return if pattern.nil?

      missing = missing_line_groups(pattern.names)
      errors.add(:line_pattern, missing_groups_message("da linha", missing)) if missing.any?
    end

    def due_date_pattern_has_required_groups
      return if due_date_pattern.blank?

      pattern = compiled_pattern(:due_date_pattern)
      return if pattern.nil?

      missing = %w[day month year] - pattern.names
      errors.add(:due_date_pattern, missing_groups_message("de vencimento", missing)) if missing.any?
    end

    def due_date_pattern_required_when_line_lacks_year
      pattern = compiled_pattern(:line_pattern)
      return if pattern.nil?

      groups = pattern.names
      return unless groups.include?("day") && groups.include?("month") && !groups.include?("date")

      errors.add(:due_date_pattern, "Datas sem ano precisam do padrão de vencimento") if due_date_pattern.blank?
    end

    def compiled_pattern(field)
      value = public_send(field)
      Regexp.new(value) if value.present?
    rescue RegexpError
      nil
    end

    def missing_line_groups(groups)
      missing = []
      missing << "description" unless groups.include?("description")
      missing << "amount" unless groups.include?("amount")
      missing << "date" unless groups.include?("date") || (groups.include?("day") && groups.include?("month"))
      missing
    end

    def missing_groups_message(subject, missing)
      "O padrão #{subject} precisa #{missing.one? ? "do grupo" : "dos grupos"} #{missing.to_sentence}"
    end
end
