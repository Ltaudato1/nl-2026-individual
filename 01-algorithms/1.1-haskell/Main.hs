import Control.Monad (unless)
import Data.List (foldl')
import qualified Data.IntMap.Strict as Map
import qualified Data.IntSet as Set
import System.Exit (die)
import Text.Read (readMaybe)

type Graph = Map.IntMap Set.IntSet

readVertex :: String -> Either String Int
readVertex token = case readMaybe token :: Maybe Integer of
    Just value | value >= 1 && value <= toInteger (maxBound :: Int) -> Right (fromInteger value)
    _ -> Left ("expected a positive integer: " ++ token)

readEdges :: [Int] -> Either String [(Int, Int)]
readEdges [] = Right []
readEdges (u:v:rest) = ((u, v) :) <$> readEdges rest
readEdges _ = Left "an edge needs two vertices"

insertEdge :: Graph -> (Int, Int) -> Graph
insertEdge graph (u, v) =
    Map.insertWith Set.union v (Set.singleton u) $
    Map.insertWith Set.union u (Set.singleton v) graph

reachable :: Graph -> Set.IntSet
reachable graph = visit Set.empty [1]
  where
    visit seen [] = seen
    visit seen (u:rest)
        | Set.member u seen = visit seen rest
        | otherwise = visit (Set.insert u seen) (Set.toList (graph Map.! u) ++ rest)

parseTree :: String -> Either String Graph
parseTree input = case words input of
    [] -> Left "expected a vertex count and edges"
    count:tokens -> do
        n <- readVertex count
        unless (n >= 2) (Left "the tree must have at least two vertices")
        edges <- traverse readVertex tokens >>= readEdges
        unless (length edges == n - 1) (Left "expected exactly N-1 edges")
        unless (all (\(u, v) -> u <= n && v <= n && u /= v) edges)
            (Left "edges must join distinct vertices from 1 to N")
        let emptyGraph = Map.fromDistinctAscList [(u, Set.empty) | u <- [1..n]]
            graph = foldl' insertEdge emptyGraph edges
        unless (Set.size (reachable graph) == n) (Left "the edges do not form a tree")
        pure graph

pruferCode :: Graph -> [Int]
pruferCode graph = encode graph initialLeaves
  where
    initialLeaves = Map.keysSet (Map.filter ((== 1) . Set.size) graph)

    encode remaining leaves
        | Map.size remaining == 2 = []
        | otherwise =
            let (leaf, otherLeaves) = Set.deleteFindMin leaves
                parent = Set.findMin (remaining Map.! leaf)
                neighbors = Set.delete leaf (remaining Map.! parent)
                nextGraph = Map.insert parent neighbors (Map.delete leaf remaining)
                nextLeaves = if Set.size neighbors == 1
                    then Set.insert parent otherLeaves
                    else otherLeaves
            in parent : encode nextGraph nextLeaves

main :: IO ()
main = do
    input <- getContents
    case parseTree input of
        Left problem -> die problem
        Right tree -> putStrLn (unwords (map show (pruferCode tree)))
