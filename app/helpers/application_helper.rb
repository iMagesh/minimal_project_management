module ApplicationHelper
  def format_hours(value)
    return "0 hrs" if value.blank?

    formatted = (value.to_f % 1).zero? ? value.to_i.to_s : value.to_f.to_s
    "#{formatted} hrs"
  end
end
