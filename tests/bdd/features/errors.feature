Feature: Distinguish validation and unhandled errors

  Scenario: A validation error returns 400 and one WARNING log entry
    Given the Rover Service runs for error handling with a captured log
    When I post an invalid command request and read the captured log
    Then the error response status is 400
    And the error response has exactly one field containing "X"
    And the captured log has exactly one JSON line
    And the log line has level "WARNING" and event "validation_error" with result null

  Scenario: An unhandled exception returns 500 and one ERROR log entry
    Given the Rover Service runs for error handling with a captured log
    And the Command Executor is replaced by a stub that raises "boom"
    When I post a valid command request
    Then the error response status is 500
    And the error response body is exactly the internal error body
    And the error response body does not contain "boom"
    And the captured log has exactly one JSON line
    And the log line has level "ERROR" and event "unhandled_error" with result null
    And the log line contains the traceback for "boom"

  Scenario: The two error classes are distinguishable by level and event alone
    Given the Rover Service runs for error handling with a captured log
    When I process one validation-error request and one unhandled-exception request
    Then the level and event pairs are ("WARNING", "validation_error") and ("ERROR", "unhandled_error") in that order
