"""Python reference for Pause's duration policies and feature ordering."""
import math

import numpy as np

ACTIONS = (10, 15, 20, 25, 35, 45)
POLICIES = ("fixed", "rules", "epsilon", "ucb", "linear")
DIMENSIONS = 13
WEIGHTS = (0.45, 0.25, 0.15, 0.15)


def eligible(minutes, energy):
    return [duration for duration in ACTIONS if duration + (5 if energy == 1 else 3) <= minutes]


def features(minutes, energy, difficulty, hour, weekday, category, rewards):
    clock = 2 * math.pi * (hour % 24) / 24
    week = 2 * math.pi * ((weekday - 1) % 7) / 7
    recent = rewards[-30:]
    ewma = recent[0] if recent else 0
    for reward in recent[1:]:
        ewma = 0.8 * ewma + 0.2 * reward
    return np.array([1, min(120, max(0, minutes)) / 120, (energy - 1) / 2, (difficulty - 1) / 2,
                     math.sin(clock), math.cos(clock), math.sin(week), math.cos(week),
                     category == 1, category == 2, category == 3, ewma, bool(recent)])


def feedback_reward(values, weights=WEIGHTS):
    observed = [(value, weight) for value, weight in zip(values, weights)
                if value is not None and math.isfinite(value) and 0 <= value <= 1]
    mass = sum(weight for _, weight in observed)
    return sum(value * weight for value, weight in observed) / mass if mass >= 0.25 else None


def linear_estimate(vector, observations, discount):
    """Reference solver used by cross-language fixtures."""
    matrix = np.eye(len(vector))
    response = np.zeros(len(vector))
    for age, (previous, reward) in enumerate(reversed(observations)):
        weight = discount ** age
        matrix += weight * np.outer(previous, previous)
        response += weight * reward * previous
    return estimate(vector, matrix, response)


def estimate(vector, matrix, response):
    solutions = np.linalg.solve(matrix, np.column_stack((response, vector)))
    contributions = vector * solutions[:, 0]
    return contributions.sum(), math.sqrt(max(0, vector @ solutions[:, 1])), contributions


class Policy:
    def __init__(self, name, alpha=0.65, discount=0.98, dimensions=13):
        self.name, self.alpha, self.discount = name, alpha, discount
        self.history = []
        self.arms = {arm: [] for arm in ACTIONS}
        self.identity = np.eye(dimensions)
        self.matrices = {arm: self.identity.copy() for arm in ACTIONS}
        self.responses = {arm: np.zeros(dimensions) for arm in ACTIONS}

    def update(self, arm, x, reward, intention):
        if len(self.history) == 120:
            old_arm, _, _, _ = self.history.pop(0)
            self.arms[old_arm].pop(0)
            self._rebuild(old_arm)
        self.history.append((arm, x, reward, intention))
        self.arms[arm].append((x, reward))
        self.matrices[arm] = self.identity + self.discount * (self.matrices[arm] - self.identity) + np.outer(x, x)
        self.responses[arm] = self.discount * self.responses[arm] + reward * x

    def _rebuild(self, arm):
        self.matrices[arm] = self.identity.copy()
        self.responses[arm].fill(0)
        for x, reward in self.arms[arm]:
            self.matrices[arm] = self.identity + self.discount * (self.matrices[arm] - self.identity) + np.outer(x, x)
            self.responses[arm] = self.discount * self.responses[arm] + reward * x

    def choose(self, candidates, x, energy, difficulty, exploration_draw):
        if self.name == "fixed":
            return min(candidates, key=lambda a: abs(a - 25))
        if self.name == "rules" or (self.name == "linear" and len(self.history) < 10):
            target = (15, 25, 35)[energy - 1] - (5 if difficulty == 3 else 0)
            durations = sorted(arm for arm, _, _, intention in self.history if intention == 1)
            if len(durations) >= 3:
                target = (2 * target + durations[len(durations) // 2]) // 3
            return min(candidates, key=lambda a: abs(a - target))
        if self.name == "linear":
            scores = {}
            for arm in candidates:
                mean, uncertainty, _ = estimate(x, self.matrices[arm], self.responses[arm])
                scores[arm] = mean + self.alpha * uncertainty
            return max(candidates, key=scores.__getitem__)
        if self.name == "epsilon" and exploration_draw < 0.1:
            return candidates[min(len(candidates) - 1, int(exploration_draw * 10 * len(candidates)))]

        def score(arm):
            rewards = self.arms[arm]
            mean = sum(reward for _, reward in rewards) / max(1, len(rewards))
            bonus = math.sqrt(2 * math.log(len(self.history) + 2) / max(1, len(rewards))) if self.name == "ucb" else 0
            return mean + bonus

        return max(candidates, key=score)
