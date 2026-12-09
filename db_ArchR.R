suppressPackageStartupMessages({
  library(ArchR)
  library(dplyr)
  library(data.table)
  library(stringr)
})

args <- commandArgs(trailingOnly = TRUE)

wd <- args[1]
RDS_dir <- file.path(wd, "RDS")
if (!dir.exists(RDS_dir)) dir.create(RDS_dir, recursive = TRUE)
fig_dir <- file.path(wd, "fig")

sample <- as.character(args[2])
ar_dir <- file.path(wd, paste0("ArchR/", sample))
if (!dir.exists(ar_dir)) dir.create(ar_dir, recursive = TRUE)

setwd(ar_dir)
set.seed(1)

n_cpu <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", unset = 1))
addArchRThreads(threads = n_cpu)
addArchRGenome(as.character(args[3]))
archr_group <- if (length(args) >= 4L) args[4] else "auto"
#--------------------rm doublets--------------------

inf <- file.path(wd, paste0("text/", sample, "_sort.tsv.gz"))
names(inf) <- sample

fF <- if (archr_group == "m") {
  100
} else if (str_ends(sample, "_t")) {
  500
} else {
  1000
}

message(fF)

ArrowFiles <- createArrowFiles(
  inputFiles = inf,
  sampleNames = names(inf),
  minTSS = 0,
  minFrags = fF, 
  addTileMat = TRUE,
  addGeneScoreMat = F
)

doubScores <- addDoubletScores(
  input = ArrowFiles,
  k = 10,
  knnMethod = "UMAP",
  LSIMethod = 1
)

proj <- ArchRProject(
  ArrowFiles = ArrowFiles,
  outputDirectory = ar_dir,
  copyArrows = TRUE
)

barcodes_before <- sub(".*#", "", proj$cellNames)

proj <- filterDoublets(ArchRProj = proj)

barcodes_after <- sub(".*#", "", proj$cellNames)
barcodes_removed <- setdiff(barcodes_before, barcodes_after)

write.table(barcodes_before,
            file = file.path(wd, paste0("ArchR/", sample, "_barcodes_b.txt")),
            quote = FALSE,
            row.names = FALSE,
            col.names = FALSE)
write.table(barcodes_after,
            file = file.path(wd, paste0("ArchR/", sample, "_barcodes_a.txt")),
            quote = FALSE,
            row.names = FALSE,
            col.names = FALSE)


