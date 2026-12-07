from __future__ import annotations

import argparse
from datetime import datetime, timezone

from kfp import Client
from pipeline import iris_train_and_predict


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--endpoint", default="http://127.0.0.1:3000")
    parser.add_argument("--sepal-length", type=float, default=5.1)
    parser.add_argument("--sepal-width", type=float, default=3.5)
    parser.add_argument("--petal-length", type=float, default=1.4)
    parser.add_argument("--petal-width", type=float, default=0.2)
    parser.add_argument(
        "--run-name",
        default="iris-prediction-" + datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S"),
    )
    args = parser.parse_args()

    client = Client(host=args.endpoint)
    print(f"KFP endpoint: {args.endpoint}")
    print(f"Pipeline: {iris_train_and_predict.name}")
    print(f"Run name: {args.run_name}")

    run = client.create_run_from_pipeline_func(
        iris_train_and_predict,
        arguments={
            "sepal_length": args.sepal_length,
            "sepal_width": args.sepal_width,
            "petal_length": args.petal_length,
            "petal_width": args.petal_width,
        },
        experiment_name="iris-local-experiment",
        run_name=args.run_name,
    )
    print(f"RUN_ID={run.run_id}")
    print(f"RUN_LINK={args.endpoint}/#/runs/details/{run.run_id}")

    result = client.wait_for_run_completion(run.run_id, timeout=1800)
    state = result.state
    print(f"RUN_STATE={state}")
    if state != "SUCCEEDED":
        raise SystemExit(f"Pipeline run did not succeed (state={state})")


if __name__ == "__main__":
    main()
