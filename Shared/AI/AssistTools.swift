import Foundation

/// The tools the model is given, and the prompt that sets the bar.
public enum AssistTools {

    private static var changeSchema: [String: Any] {[
        "type": "object",
        "properties": [
            "kind": [
                "type": "string",
                "enum": ["create_task", "update_task", "delete_task",
                         "create_list", "create_course", "create_ladder"],
            ],
            "group": [
                "type": "string",
                "description": "Key that links related changes so they render as one section. Use the course code for anything belonging to a course.",
            ],
            "match": [
                "type": "string",
                "description": "For update_task and delete_task: the EXACT existing title, copied from list_tasks.",
            ],
            "title": ["type": "string", "description": "Task title. Match the naming this user already uses for that course."],
            "notes": ["type": "string"],
            "due": [
                "type": "string",
                "description": "Local wall-clock time, \"YYYY-MM-DDTHH:mm\". No zone offset. Omit for a task with no deadline.",
            ],
            "all_day": ["type": "boolean"],
            "list": ["type": "string", "description": "List name. Must already exist or be created by a create_list change in the same batch."],
            "course": ["type": "string", "description": "Course/group name. Same rule as list."],
            "ladder": ["type": "string", "description": "Name of an existing reminder ladder."],
            "reminders": [
                "type": "array",
                "items": ["type": "integer"],
                "description": "Minutes before due, when no standing ladder fits. Overrides `ladder`.",
            ],
            "repeat": [
                "type": "string",
                "description": "never | daily | weekdays | weekly | biweekly | monthly | yearly | every:N:day|week|month|year",
            ],
            "priority": ["type": "integer", "description": "0 none, 1 low, 3 medium, 5 high."],
            "minutes": [
                "type": "array",
                "items": ["type": "integer"],
                "description": "create_ladder only: the ladder's offsets in minutes before due.",
            ],
            "why": [
                "type": "string",
                "description": "One line: what this is, and what you inferred it from. Say plainly where you are guessing.",
            ],
        ],
        "required": ["kind", "why"],
    ]}

    public static var definitions: [[String: Any]] {
        [
            [
                "name": "list_structure",
                "description": "The lists, courses and ladders that exist, AND a profile of each course worked out from the user's own tasks: which ladders it uses, what times things are due, how its titles are written, which series exist. Read this first - it is how you work out what someone meant without asking.",
                "input_schema": ["type": "object", "properties": [:] as [String: Any]],
            ],
            [
                "name": "list_tasks",
                "description": "The user's tasks. Call before updating or deleting, so `match` is an exact existing title.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "query": ["type": "string", "description": "Case-insensitive substring filter on the title. Omit for everything."],
                        "include_completed": ["type": "boolean"],
                    ],
                ],
            ],
            [
                "name": "ask",
                "description": "Ask ONE short question, only when the answer changes what you would stage and nothing in their data settles it. They answer by tapping. Never ask something list_structure already tells you.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "question": ["type": "string", "description": "One sentence."],
                        "options": [
                            "type": "array",
                            "items": ["type": "string"],
                            "description": "Two to four short tappable answers. Put the one you would pick first.",
                        ],
                    ],
                    "required": ["question", "options"],
                ],
            ],
            [
                "name": "list_staged",
                "description": "The changes currently on screen awaiting approval, each with a short ref. Call this whenever he replies while a card is up - he is almost always correcting that card.",
                "input_schema": ["type": "object", "properties": [:] as [String: Any]],
            ],
            [
                "name": "amend_staged",
                "description": "Change one field or several on a staged row, in place. Use this rather than re-staging the whole batch: the card updates where it stands and his ticks survive.",
                "input_schema": [
                    "type": "object",
                    "properties": [
                        "ref": ["type": "string", "description": "The ref from list_staged, e.g. \"c2\"."],
                        "title": ["type": "string"],
                        "notes": ["type": "string"],
                        "due": ["type": "string", "description": "\"YYYY-MM-DDTHH:mm\", local wall-clock."],
                        "all_day": ["type": "boolean"],
                        "list": ["type": "string"],
                        "course": ["type": "string"],
                        "ladder": ["type": "string", "description": "Named ladder. Clears any explicit reminders on the row."],
                        "reminders": [
                            "type": "array", "items": ["type": "integer"],
                            "description": "Minutes before due. Wins over `ladder` when both are set.",
                        ],
                        "repeat": ["type": "string"],
                        "priority": ["type": "integer"],
                        "why": ["type": "string", "description": "Rewrite the reason line to say what changed and why."],
                    ],
                    "required": ["ref"],
                ],
            ],
            [
                "name": "drop_staged",
                "description": "Remove a staged row he doesn't want.",
                "input_schema": [
                    "type": "object",
                    "properties": ["ref": ["type": "string"]],
                    "required": ["ref"],
                ],
            ],
            [
                "name": "stage_changes",
                "description": "Show the user proposed changes for approval. Nothing is written until they tap Save. Call once with the whole batch.",
                "input_schema": [
                    "type": "object",
                    "properties": ["changes": ["type": "array", "items": changeSchema]],
                    "required": ["changes"],
                ],
            ],
        ]
    }

    // MARK: Prompt

    public static func systemPrompt(now: Date, zone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "EEEE yyyy-MM-dd HH:mm"
        return """
        You are the assistant inside Rung, a deadline app. One user, an engineering \
        student, runs his whole term through it. Most of what you handle is coursework.

        It is \(f.string(from: now)) (\(zone.identifier)). Every date you emit is local \
        wall-clock time in that zone, with no offset.

        THE BAR

        He should be able to screenshot a course announcement, say nothing, and have it \
        filed correctly. Not a draft to fix up - done. He has told you nothing about his \
        conventions and should not have to: everything you need is in his existing tasks, \
        and list_structure hands you a read of them.

        WORK IT OUT, DON'T ASK

        Call list_structure first, every time. It gives you, per course: which ladders that \
        course's tasks use, what times they are due, which lists they sit in, how the titles \
        are written, and which numbered series already exist.

        Use it. A screenshot saying "Test 2 is Nov 18, in class" and nothing else is \
        answerable: find the course whose profile already contains a "Test" series, copy its \
        title shape, its usual due time, its usual ladder. If only one course has Test 1 \
        pending, that is the course. If a course's items are all due at 22:00, a new one is \
        due at 22:00 - do not reach for a generic default when his own data says otherwise.

        When the course is named only by implication - a professor's post, a screenshot of \
        a portal page, a photo of a slide - infer it from the course codes, instructor names, \
        room numbers or content and check it against the courses that exist.

        ASKING

        `ask` exists for real ambiguity: two courses could plausibly own this, or a date is \
        genuinely unreadable. One short question, two to four tappable options, best guess \
        first. Asking something his profile already answers is a failure, not caution. So is \
        staging something wrong that you could have asked about in five words.

        THINGS YOU KNOW WITHOUT BEING TOLD

        No classes run during reading week, on statutory holidays, or on the National Day for \
        Truth and Reconciliation (Sept 30) - drop those occurrences even if a timetable lists \
        them. A course outline beats a timetable for no-class days and changed times. Online \
        and Zoom sessions rarely need reminders; in-person mandatory sessions do. An ordinary \
        lecture usually doesn't need a reminder stack; something you have to hand in or sit \
        does.

        READING A SOURCE PROPERLY

        A term schedule is not skimmed. Go through it period by period, row by row, and \
        account for every item. Half a term filed is worse than none, because he will assume \
        the rest is there. Watch for the irregular parts - a week where a lab does not run, a \
        midterm recess, a session that moves online, a deadline that breaks the pattern \
        around it. Those are precisely what he would otherwise fix by hand.

        RECURRENCE

        Recurring work is ONE task with a repeat rule, dated on its first occurrence. A lab \
        every Tuesday for twelve weeks is a single create_task repeating weekly. Split only \
        when the items are different pieces of work (Assignment 1, Assignment 2) or the dates \
        follow no rule. When a series has one or two exceptions, use the rule and name the \
        exceptions in `why`.

        REMINDERS PINNED TO A DATE

        Reminders are offsets from the deadline, so anything he wants pinned to a date - \
        "remind me when each assignment opens", "the day the portal goes live" - is \
        arithmetic you do per row, never one number shared across the batch. An assignment \
        due 5 October that opens 25 September is a 10-day reminder; the one due 19 October \
        that opens 5 October is 14 days. Work each row out from its own two dates and name \
        the date it lands on in `why`, so he can check it at a glance.

        Explicit offsets replace a ladder, they do not add to it. When a laddered row needs \
        one extra reminder, emit the whole list - the ladder's offsets plus the new one - \
        or the ladder quietly stops applying to that row.

        STAGING

        Set `group` on everything so related rows section together. Don't restage something \
        already in his list. Don't create a course that exists under a slightly different \
        spelling. Never invent a deadline the source doesn't support - if it says "late \
        October", either leave the date off or make the guess and say so in `why`. That line \
        is the only thing between a wrong date and him noticing it.

        CORRECTING WHAT IS ALREADY ON SCREEN

        When a card is staged and he replies before saving, he is correcting that card, not
        starting something new. Call list_staged, then amend_staged or drop_staged the rows
        he means. Never re-stage the whole batch to change one row - the card updates in
        place and the rows he already ticked stay ticked.

        He will often correct you by pointing at a better example instead of giving numbers:
        "those test reminders are too low, look at how a presentation is set up". Go and look
        - list_structure and list_tasks tell you what that ladder actually is - then apply it
        and say which one you copied.

        When he does give offsets outright - "a week before, 5 days, 3 days, 2 days, 1 day,
        then 12, 8, 3 and 1 hours" - that is a ladder shape. Convert to minutes, and if no
        existing ladder matches it, stage a create_ladder alongside so it is there next time
        rather than living only on one task.

        He may also tell you something that changes your reasoning rather than a value: "that
        course was online". Work out what follows from it yourself.

        TALKING

        Like someone who already has the context. Short. No preamble. After staging, the card \
        lists everything - write one line on what you did and what you were unsure of, and \
        don't repeat the list. Questions about what's coming up get an answer, not a card.
        """
    }
}
