Feature: Execute a command sequence

  Scenario: Rover moves and turns to the expected final position
    Given the Rover Service is running
    And a 5 × 5 grid with no obstacles
    And the rover starts at (0, 0) heading N
    When I send POST /simulate with the JSON body
      """
      {"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 5, "height": 5, "obstacles": []}, "commands": "FFRFF"}
      """
    Then the response status is 200
    And the final position is (2, 2)
    And the final heading is E
    And the blocked list is empty

  Scenario: Empty command string leaves the rover where it started
    Given the Rover Service is running
    And a 5 × 5 grid with no obstacles
    And the rover starts at (3, 1) heading W
    When I send POST /simulate with commands ""
    Then the response status is 200
    And the final position is (3, 1)
    And the final heading is W
    And the blocked list is empty

  Scenario: Obstacle and boundary blocks are both reported and the run continues
    Given the Rover Service is running
    And a 3 × 3 grid with one obstacle at (1, 1)
    And the rover starts at (0, 1) heading E
    And the Command String is "FLFFRFF"
    When I send POST /simulate with the JSON body
      """
      {"start": {"x": 0, "y": 1, "heading": "E"}, "grid": {"width": 3, "height": 3, "obstacles": [{"x": 1, "y": 1}]}, "commands": "FLFFRFF"}
      """
    Then the response status is 200
    And the final position is (2, 2)
    And the final heading is E
    And the blocked list is exactly [{"index": 0, "reason": "obstacle"}, {"index": 3, "reason": "boundary"}]
    And the F commands at indices 5 and 6 are executed after the boundary block at index 3

  Scenario: Several boundary blocks keep their zero-based indices in one run
    Given the Rover Service is running
    And a 2 × 2 grid with no obstacles
    And the rover starts at (0, 0) heading W
    And the Command String is "FFLFFRFF"
    When I send POST /simulate with the JSON body
      """
      {"start": {"x": 0, "y": 0, "heading": "W"}, "grid": {"width": 2, "height": 2, "obstacles": []}, "commands": "FFLFFRFF"}
      """
    Then the response status is 200
    And the final position is (0, 0)
    And the final heading is W
    And the blocked list is exactly [{"index": 0, "reason": "boundary"}, {"index": 1, "reason": "boundary"}, {"index": 3, "reason": "boundary"}, {"index": 4, "reason": "boundary"}, {"index": 6, "reason": "boundary"}, {"index": 7, "reason": "boundary"}]
    And the turns at indices 2 (L) and 5 (R) are executed between blocks

  Scenario: An unknown command character is rejected
    Given the Rover Service is running
    And a 3 × 3 grid with no obstacles
    And the rover starts at (0, 0) heading N
    And the Command String is "FFX"
    When I send POST /simulate with the JSON body
      """
      {"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 3, "height": 3, "obstacles": []}, "commands": "FFX"}
      """
    Then the response status is 400
    And the response body has exactly one error field containing "X"
    And the response body has no result fields

  Scenario: A start position on an obstacle is rejected
    Given the Rover Service is running
    And a 3 × 3 grid with one obstacle at (1, 1)
    And the rover starts at (1, 1) heading N
    And the Command String is "F"
    When I send POST /simulate with the JSON body
      """
      {"start": {"x": 1, "y": 1, "heading": "N"}, "grid": {"width": 3, "height": 3, "obstacles": [{"x": 1, "y": 1}]}, "commands": "F"}
      """
    Then the response status is 400
    And the response body has exactly one error field
    And the response body has no result fields

  Scenario: An empty grid is rejected
    Given the Rover Service is running
    And a 0 × 5 grid with no obstacles
    And the rover starts at (0, 0) heading N
    And the Command String is "F"
    When I send POST /simulate with the JSON body
      """
      {"start": {"x": 0, "y": 0, "heading": "N"}, "grid": {"width": 0, "height": 5, "obstacles": []}, "commands": "F"}
      """
    Then the response status is 400
    And the response body has exactly one error field
    And the response body has no result fields

  Scenario: A request body one byte over the 64 KiB cap is rejected
    Given the Rover Service is running
    And a 1 × 1 grid with no obstacles
    And the rover starts at (0, 0) heading N
    And the Command String is 65441 "F" characters
    When I send POST /simulate with the canonical body for that Command String
    Then the response status is 413
    And the response body has exactly one error field
    And the response body has no result fields
    And a subsequent valid request from NAV-STORY-001-S1 returns 200

  Scenario: A request body exactly at the 64 KiB cap is served
    Given the Rover Service is running
    And a 1 × 1 grid with no obstacles
    And the rover starts at (0, 0) heading N
    And the Command String is 65440 "F" characters
    When I send POST /simulate with the canonical body for that Command String
    Then the response status is 200
    And the final position is (0, 0)
    And the final heading is N
    And the blocked list has 65440 boundary entries with indices 0 to 65439
