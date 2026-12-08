import json
import re
import unittest
from pathlib import Path

import numpy as np

from research.bandits import POLICIES, eligible, feedback_reward, features, linear_estimate
from research.benchmark import environment, run
from research.pilot_analysis import summarize, synthetic, validate


class ResearchTests(unittest.TestCase):
    def test_readme_and_research_document_relative_links(self):
        documents = [Path("README.md"), Path("CONTRIBUTIONS.md")]
        documents += [Path("docs") / path for path in ("ADAPTIVE_IMPLEMENTATION.md", "ALGORITHM_DESIGN.md",
                                                        "PILOT_PROTOCOL.md", "REPRODUCIBILITY.md",
                                                        "RESEARCH_REPORT.md", "THREAT_MODEL.md")]
        for document in documents:
            for link in re.findall(r"\]\(([^)]+)\)", document.read_text()):
                target = link.split("#", 1)[0]
                if target and "://" not in target and not target.startswith("mailto:"):
                    self.assertTrue((document.parent / target).exists(), f"{document}: {target}")

    def test_cross_language_fixture(self):
        fixture = json.loads(Path("research/policy_fixture.json").read_text())
        observations = [(np.array(row["features"]), row["reward"]) for row in fixture["observations"]]
        expected, uncertainty, parts = linear_estimate(np.array(fixture["context"]), observations, fixture["discount"])
        self.assertAlmostEqual(expected, fixture["expectedReward"], places=9)
        self.assertAlmostEqual(uncertainty, fixture["expectedUncertainty"], places=9)
        np.testing.assert_allclose(parts, fixture["expectedContributions"], rtol=0, atol=1e-9)

    def test_bounds_and_missing_feedback(self):
        self.assertEqual(eligible(28, 1), [10, 15, 20])
        self.assertIsNone(feedback_reward([None, None, None, None]))
        self.assertEqual(feedback_reward([1, None, None, None]), 1)
        self.assertTrue(np.all(np.abs(features(45, 1, 3, 6, 2, 1, [])) <= 1))

    def test_policy_reproducibility_and_constraints(self):
        config = json.loads(Path("research/config.json").read_text())
        for policy in POLICIES:
            left = run("changing", 123, 65, 0.4, config, policy)
            right = run("changing", 123, 65, 0.4, config, policy)
            self.assertEqual(left[:2], right[:2])
            self.assertEqual(left[3], right[3])
            self.assertEqual(left[4], 0)
            self.assertTrue(all(0 <= value <= 1 for value in left[0]))
        stream = list(environment("sparse", 123, 65, 0.4, 4))
        self.assertTrue(any(row[2] for row in stream))
        self.assertTrue(any(row[3] > 0 for row in stream))

    def test_participant_level_output_and_allowlist(self):
        records = synthetic()
        output = summarize(records)
        self.assertEqual(sum(group["participants"] for group in output["conditions"].values()), 24)
        self.assertGreater(sum(group["sessions_missing_intention"] for group in output["conditions"].values()), 0)
        with self.assertRaises(ValueError):
            validate({**records[0], "email": "excluded"})
        with self.assertRaises(ValueError):
            summarize(records + [records[0]])


if __name__ == "__main__":
    unittest.main()
