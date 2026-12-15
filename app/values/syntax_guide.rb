# The markup examples the help page and the cheat sheet next to the entry field show.
#   spec/values/syntax_guide_spec.rb parses every one of them, so the help cannot
#   drift from what EntryLog accepts.
#
# `parsed` maps EntryLog readers to what they return for `log`; `issues` lists the
#   issue codes, and an example without that key must parse without any.
#
class SyntaxGuide
  Example = Data.define(:markup, :log, :meaning, :parsed)

  EXAMPLES = [
    Example.new(
      markup: "#tag", log: "Reviewed #PR123 with #design",
      meaning: "Tags the entry. A tag starts with a letter or digit and may contain - _ /. " \
               "Case does not matter, and every tag links to all entries carrying it.",
      parsed: { tags: %w[pr123 design] }
    ),
    Example.new(
      markup: "start@", log: "start@09:00",
      meaning: "Your working day started / will start at 09:00.",
      parsed: { day_start_minutes: 9 * 60 }
    ),
    Example.new(
      markup: "start@", log: "start@9.00",
      meaning: "The same. Every clock time can be written as 9:00, 09:00, 9.00, 09.00, 900 or 0900: " \
               "the last two digits are the minutes.",
      parsed: { day_start_minutes: 9 * 60 }
    ),
    Example.new(
      markup: "start@", log: "start@0900",
      meaning: "The same. Every clock time can be written as 9:00, 09:00, 9.00, 09.00, 900 or 0900: " \
               "the last two digits are the minutes.",
      parsed: { day_start_minutes: 9 * 60 }
    ),
    Example.new(
      markup: "start@", log: "start@0:00",
      meaning: "Midnight, the start of the day. Times run from 0:00 to 24:00, so work past midnight has to be logged on the next day.",
      parsed: { day_start_minutes: 0 }
    ),
    Example.new(
      markup: "end@", log: "end@24:00",
      meaning: "Midnight, the end of the day. Times run from 0:00 to 24:00, so work past midnight has to be logged on the next day.",
      parsed: { day_end_minutes: 24 * 60 }
    ),
    Example.new(
      markup: "end@", log: "end@17:30",
      meaning: "Your working day ended / will end at 17:30.",
      parsed: { day_end_minutes: (17 * 60) + 30 }
    ),
    Example.new(
      markup: "from@ to@", log: "#Call with the client from@11:00 to@12:30",
      meaning: "A time range. It lasts 1h30m and counts for #call.",
      parsed: { from_minutes: 11 * 60, to_minutes: (12 * 60) + 30, duration_minutes: 90, timed_tag: "call" }
    ),
    Example.new(
      markup: "for~", log: "#Planning for~1h30m",
      meaning: "A duration without clock times.",
      parsed: { duration_minutes: 90 }
    ),
    Example.new(
      markup: "for~", log: "#Planning for~1h30",
      meaning: "The same. After whole hours, two digits from 00 to 59 are the minutes.",
      parsed: { duration_minutes: 90 }
    ),
    Example.new(
      markup: "for~", log: "#CodeReview for~45m",
      meaning: "Minutes only.",
      parsed: { duration_minutes: 45 }
    ),
    Example.new(
      markup: "for~", log: "#Workshop for~2.5h",
      meaning: "Decimal hours: 2h30m.",
      parsed: { duration_minutes: 150 }
    ),
    Example.new(
      markup: "#tag for~", log: "#call for~40m",
      meaning: "40m for #call. A time counts for the tag on its own line, and never changes the working time.",
      parsed: { duration_minutes: 40, timed_tag: "call" }
    ),
    Example.new(
      markup: "#tag for~", log: "from@10:00 to@11:00 #KickOffMeeting",
      meaning: "1h for #kickoffmeeting. Tags are shown in lowercase.",
      parsed: { duration_minutes: 60, timed_tag: "kickoffmeeting" }
    ),
    Example.new(
      markup: "#tag for~", log: "for~1h30 #presenting #kickoff #PR123",
      meaning: "Several tags on one line with a time: it counts for none of them, and the line is listed as an issue.",
      parsed: { duration_minutes: 90, timed_tag: nil, issues: %i[ambiguous_tag_time] }
    ),
    Example.new(
      markup: "#break", log: "#break for~30m",
      meaning: "A break. Its duration is subtracted from the time between start@ and end@.",
      parsed: { tags: %w[break], duration_minutes: 30 }
    ),
    Example.new(
      markup: "#break", log: "#break from@12:30 to@13:00",
      meaning: "The same break, as a time range.",
      parsed: { tags: %w[break], duration_minutes: 30 }
    ),
    Example.new(
      markup: "#break", log: "#break for~0m",
      meaning: "No break today. Keep the line anyway: 0m is a valid duration.",
      parsed: { tags: %w[break], duration_minutes: 0 }
    ),
    Example.new(
      markup: "#break", log: "#break #lunch for~30m",
      meaning: "A break as well. #break is no tag for times, so the 30m are not counted for #lunch, and the line is listed as an issue.",
      parsed: { tags: %w[break lunch], duration_minutes: 30, timed_tag: nil, issues: %i[break_with_tag] }
    ),
    Example.new(
      markup: "#break", log: "#break lunch",
      meaning: "A break needs a for~ or from@ / to@. Without one nothing is subtracted, and the line is listed as an issue.",
      parsed: { tags: %w[break], duration_minutes: nil, issues: %i[break_without_time] }
    )
  ].freeze

  # What looks like markup but stays plain text.
  NOT_MARKUP = [
    Example.new(
      markup: nil, log: "Mailed team#design",
      meaning: "Markup only counts at the start of the log or after a space, so this is no tag.",
      parsed: { tags: [] }
    ),
    Example.new(
      markup: nil, log: "Planning for~90",
      meaning: "A duration needs its unit, h or m. A typo stays in the text and is listed as an issue above your entries.",
      parsed: { duration_minutes: nil, issues: %i[invalid_duration] }
    ),
    Example.new(
      markup: nil, log: "Planning for~1h5",
      meaning: "Minutes without a unit need two digits: for~1h05 or for~1h5m.",
      parsed: { duration_minutes: nil, issues: %i[invalid_duration] }
    ),
    Example.new(
      markup: nil, log: "Planning for~1h75",
      meaning: "An hour has no 75 minutes, with or without the m. Write for~2h15, for~2h15m or for~135m.",
      parsed: { duration_minutes: nil, issues: %i[invalid_duration] }
    ),
    Example.new(
      markup: nil, log: "start@9",
      meaning: "A clock time needs its two minute digits: start@9:00, start@9.00 or start@900.",
      parsed: { day_start_minutes: nil, issues: %i[invalid_time] }
    ),
    Example.new(
      markup: nil, log: "end@25:30",
      meaning: "There is no 25:30. End the day with end@24:00 and log the rest on the next day.",
      parsed: { day_end_minutes: nil, issues: %i[invalid_time] }
    )
  ].freeze

  # One day's logs and the working time they add up to: end@ - start@ - breaks.
  DAY = [ "start@09:00", "#break for~30m", "end@17:30" ].freeze
  DAY_TOTAL = "8h"
end
