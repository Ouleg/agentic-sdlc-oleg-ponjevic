Feature: Distinguish validation and unhandled errors

  Scenario: A validation error returns 400 and one WARNING log entry
    Given the Rover Service runs for error handling with a captured log
    When I post an invalid command request and read the captured log
    Then the error response status is 400
    And the error response has exactly one field containing "X"
    And the captured log has exactly one JSON line
    And the log line has level "WARNING" and event "validation_error" with result null
