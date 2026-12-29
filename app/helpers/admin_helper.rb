module AdminHelper
  def get_log_line_class(content)
    line = content.to_s.scrub.downcase.gsub(/\b(?:0|no) (?:errors?|exceptions?|warnings?)\b/, "")

    return "error" if line.match?(/error|exception|fatal/)
    return "warning" if line.include?("warn")
    return "success" if line.match?(/\bsuccess/)
    return "info" if line.match?(/info|started|completed/)

    ""
  end

  LOG_LEVEL_STATS = { "error" => :errors, "warning" => :warnings, "info" => :info, "success" => :success }.freeze

  def calculate_log_stats(log_content)
    stats = { errors: 0, warnings: 0, info: 0, success: 0 }

    log_content.each do |line|
      level = get_log_line_class(line[:content])
      stat = LOG_LEVEL_STATS[level]
      stats[stat] += 1 if stat
    end

    stats
  end
end
