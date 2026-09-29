class ImportFormat < ApplicationRecord
  CSV_ONLY_FIELDS = %i[csv_header date_column amount_column description_column identifier_column].freeze
  PDF_ONLY_FIELDS = %i[identification_text due_date_pattern section_pattern candidate_pattern line_pattern printed_total_pattern total_excluded_prefix].freeze

  belongs_to :user
  has_many :accounts, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { scope: :user_id, case_sensitive: false }

  enum :file_type, { csv: "csv", pdf: "pdf" }, validate: true
  enum :amount_format, { decimal_point: "decimal_point", decimal_comma: "decimal_comma" }, validate: true
  enum :sign, { as_is: "as_is", negate: "negate" }, validate: true

  scope :ordered, -> { order(Arel.sql("lower(name)")) }

  before_validation :blank_fields_for_other_file_type

  validate :required_fields_present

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
end
