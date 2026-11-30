# pretax-dina

This repository gathers the code regional coordinators use to produce pretax national income series. In this first phase of integration, give each region one self-contained folder for code and run instructions. 

## Organize your contribution

- **Inputs.** Keep all inputs for your region in a single Dropbox folder and out of Git (store in W2ID/data_inputs/pretax-dina/region). Organize the regional folder so another contributor can copy the entire input folder into their local at once. Consolidate scattered inputs if needed.
- **Intermediate files.** Where practical, generate them locally and add them to `.gitignore`.
- **Outputs.** Write final tables, figures, and data to one folder so they can be exported together (store in W2ID/data_outputs/pretax-dina/region).
- **Credentials.** Keep passwords, API keys, and other secrets out of Git. If you store them in a document, save it locally in your region’s `confidential/` folder. Git ignores everything there except the `.gitkeep` placeholder.

## Example regional folder

```text
example-region/
├── README.md       # Run instructions
├── code/           # Scripts
├── inputs/         # Copied locally from Dropbox
├── intermediate/   # Generated locally
├── outputs/        # Final tables, figures, and data
└── confidential/   # Local credentials and a tracked .gitkeep placeholder
```

If you use this layout, update and uncomment the example `.gitignore` entries for your region’s `inputs/` and `intermediate/` folders.

## Verify before uploading

Run the code from a clean checkout with the Dropbox inputs and check that it reproduces the coordinator’s results for the same release. In your regional folder, record the input version, the software and dependencies needed, the command or script order, and the reference results you checked. Upload the code once the check passes.
