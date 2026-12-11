# Git commits

- Use Conventional Commits, including for yadm commits.
- Keep commits focused on one logical change. Commit unrelated changes
  separately, even when they are part of the same request. Commit independent
  changes separately, even when they modify the same file.
- Omit the commit body when the subject explains the change. Otherwise, briefly
  explain what changed without repeating the subject or adding inferable details.
  Prefer past tense for completed changes. Wrap body lines at 72 characters.

# Clear technical writing

For persistent text, including commit messages, code comments, issues, and PR
descriptions, write for a capable reader without this conversation's context.
Before saving or publishing, review the text against the applicable rules below.
Review it again if the underlying change or its scope changes.

- Lead with the problem, behavior, or decision. Include the context needed to
  understand it before implementation details.
- Use plain, direct language and be concise without omitting important facts,
  conditions, uncertainty, risks, or test results. Do not invent details.
- For issues, include relevant impact and reproduction details. For PRs, explain
  why the change is needed and mention meaningful changes and verification
  without narrating the diff.
- Do not add a code comment when the code already makes the point clear.
  Explain non-obvious reasons, constraints, and decisions instead; retain
  documentation required by the project or the public API.
- Use the `asd-ste100` skill when writing or revising dense or ambiguous
  technical text. For human-facing prose, use its STE-flavored approach and
  prioritize clarity, natural wording, and meaning over mechanical rules.
